"""Variable-radius backdrop for the centered launcher and bottom dock."""

import ctypes
import os
from pathlib import Path
from tempfile import NamedTemporaryFile

from PyQt6.QtCore import QStandardPaths
from PyQt6.QtGui import QPainterPath, QRegion


def request_window_blur(window):
    """Request real compositor blur under the launcher, excluding its shadow."""
    try:
        from PyQt6 import sip
        # This Kubuntu build ships KF6WindowSystem without Python bindings.
        # Its Qt 6 entry point takes QWindow*, bool, and const QRegion&.
        kf = ctypes.CDLL("libKF6WindowSystem.so.6")
        enable = getattr(kf, "_ZN14KWindowEffects16enableBlurBehindEP7QWindowbRK7QRegion")
        enable.argtypes = [ctypes.c_void_p, ctypes.c_bool, ctypes.c_void_p]
        enable.restype = None
        path = QPainterPath()
        path.addRoundedRect(30, 30, window.width() - 60, window.height() - 60, 26, 26)
        region = QRegion(path.toFillPolygon().toPolygon())
        enable(sip.unwrapinstance(window), True, sip.unwrapinstance(region))
    except (ImportError, OSError, AttributeError, TypeError):
        # Translucency and the local wallpaper layers also work without KF6.
        pass


def backdrop(scene, screen):
    """Blend soft and diffuse crops of the wallpaper. No desktop capture."""
    from PIL import Image, ImageDraw, ImageFilter, ImageOps

    w, h = screen.width(), screen.height()
    if w < 556 or h < 304:
        return
    directory = Path(QStandardPaths.writableLocation(
        QStandardPaths.StandardLocation.GenericCacheLocation)) / "fancylinux" / "glass"
    directory.mkdir(parents=True, exist_ok=True)
    if scene is None:
        for path in directory.glob("*.png"):
            path.unlink(missing_ok=True)
        return

    # Keep one result per surface. Unique URLs invalidate Qt's image cache.
    panels = [
        ("launcher", (w - 556) // 2, (h - 304) // 2, 556, 304, 5, 23),
        ("dock", 0, h - 84, w, 74, 3, 12),
    ]
    if (Path(__file__).parent / "assistant").is_dir():
        pw, ph = min(852, w), min(522, h)
        panels.append(("picker", (w - pw) // 2, (h - ph) // 2, pw, ph, 12, 38))
    wallpaper = None
    for kind, x, y, width, height, near, far in panels:
        target = directory / f"{kind}-{scene.stem}-{w}x{h}.png"
        if target.exists():
            continue
        if wallpaper is None:
            with Image.open(scene) as source:
                # Match Plasma's centered, aspect-preserving crop.
                wallpaper = ImageOps.fit(source, (w, h), method=Image.Resampling.BILINEAR)
        margin = 3 * far
        left, top = max(x - margin, 0), max(y - margin, 0)
        sample = wallpaper.crop((left, top, min(w, x + width + margin), min(h, y + height + margin)))
        rect = (x - left, y - top, x - left + width, y - top + height)
        soft = sample.filter(ImageFilter.GaussianBlur(near)).crop(rect)
        diffuse = sample.filter(ImageFilter.GaussianBlur(far)).crop(rect)

        # The upper-left and lower-right lobes leave the center clearer.
        mask = Image.new("L", (width, height))
        draw = ImageDraw.Draw(mask)
        cx = width // 2
        spread = 240 if kind == "launcher" else 195
        draw.ellipse((cx - spread, 0, cx + spread * 0.6, height * 0.78), fill=255)
        draw.ellipse((cx - spread * 0.45, height * 0.28, cx + spread, height), fill=200)
        mask = mask.filter(ImageFilter.GaussianBlur(height * 0.13))
        result = Image.composite(soft, diffuse, mask)
        with NamedTemporaryFile(dir=directory, suffix=".part", delete=False) as tmp:
            result.save(tmp, format="PNG")
        os.replace(tmp.name, target)
        for previous in directory.glob(f"{kind}-*.png"):
            if previous != target:
                previous.unlink(missing_ok=True)
