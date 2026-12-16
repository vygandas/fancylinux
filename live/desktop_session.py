"""One local, explicitly requested Wayland action in a fresh portal session."""

import os
import time
from contextlib import contextmanager, suppress
from uuid import uuid4


_BUS = "org.freedesktop.portal.Desktop"
_PATH = "/org/freedesktop/portal/desktop"
_PORTAL = "org.freedesktop.portal."
_MONITOR, _POINTER, _EMBEDDED_CURSOR = 1, 2, 2
_BTN_LEFT = 0x110
_MAX_SIDE = 8192
_ARITY = {"capture": 0, "move": 2, "click": 2, "drag": 4}


def _validate(action, points):
    if (type(action) is not str or type(points) is not tuple
            or _ARITY.get(action) != len(points)
            or any(type(n) is not int or not 0 <= n < _MAX_SIDE for n in points)):
        raise ValueError("Choose one screen action with valid whole-pixel coordinates.")
    if action == "drag" and points[:2] == points[2:]:
        raise ValueError("Choose a different destination for the drag.")


def _gesture(action, points, pixels, logical, move, button):
    # Absolute portal coordinates are relative to the selected output and
    # measured in compositor units. Validate both ends before moving at all.
    if any(n >= pixels[i % 2] for i, n in enumerate(points)):
        raise ValueError(f"Choose points inside the {pixels[0]} × {pixels[1]} screen.")
    coords = [(n + 0.5) * logical[i % 2] / pixels[i % 2] for i, n in enumerate(points)]
    x, y = coords[:2]
    move(x, y)
    if action == "move":
        return
    time.sleep(0.08)
    try:
        # A D-Bus timeout can occur even after the press has taken effect.
        button(1)
        time.sleep(0.07)
        if action == "drag":
            end_x, end_y = coords[2:]
            start = time.monotonic()
            for step in range(1, 31):
                t = step / 30
                time.sleep(max(0, start + t * 0.6 - time.monotonic()))
                if time.monotonic() - start > 2:
                    raise RuntimeError("The drag took too long and was stopped.")
                ease = t * t * (3 - 2 * t)
                move(x + (end_x - x) * ease, y + (end_y - y) * ease)
            time.sleep(0.06)
    finally:
        button(0)


def _stream(grant, pointer):
    streams = grant.get("streams", ())
    if (len(streams) != 1 or grant.get("devices", 0) != (_POINTER if pointer else 0)
            or grant.get("clipboard_enabled") or "restore_token" in grant):
        raise RuntimeError("Share one monitor and only the requested controls.")
    node, props = streams[0]
    # KDE can represent a combined workspace as a single monitor stream.
    # A real output has a position, unlike a combined workspace or region.
    if (not 0 < node < 2**32 - 1 or props.get("source_type") != _MONITOR
            or len(props.get("position", ())) != 2):
        raise RuntimeError("Choose one monitor. Combined workspaces are unsupported.")
    size = props.get("logical_size", props.get("size", ()))
    if pointer and (len(size) != 2 or not all(0 < n <= _MAX_SIDE for n in size)):
        raise RuntimeError("The shared monitor has no usable coordinate mapping.")
    return node, props.get("pipewire-serial"), size


class _Portal:
    def __init__(self, bus, dbus, glib):
        self.bus, self.dbus, self.glib = bus, dbus, glib
        self.sender = bus.get_unique_name()[1:].replace(".", "_")
        self.deadline = time.monotonic() + 60

    def interface(self, name, path=_PATH):
        obj = self.bus.get_object(_BUS, path, introspect=False)
        return self.dbus.Interface(obj, _PORTAL + name)

    def request(self, method, *args, **options):
        # Subscribe before calling. Some requests complete immediately.
        token = "harness_" + uuid4().hex
        path = f"{_PATH}/request/{self.sender}/{token}"
        loop = self.glib.MainLoop()
        answers = []

        def receive(code, result):
            answers.append((code, result))
            loop.quit()

        match = self.bus.add_signal_receiver(receive, signal_name="Response",
                                             dbus_interface=_PORTAL + "Request",
                                             bus_name=_BUS, path=path)
        try:
            opts = self.dbus.Dictionary(options, signature="sv")
            opts["handle_token"] = token
            if method(*args, opts, timeout=4) != path:
                raise RuntimeError("The desktop portal returned an unexpected request.")
            wait = int((self.deadline - time.monotonic()) * 1000)
            if wait > 0 and not answers:
                timer = self.glib.timeout_add(wait, loop.quit)
                try:
                    loop.run()
                finally:
                    if answers:
                        self.glib.source_remove(timer)
            if not answers:
                with suppress(self.dbus.DBusException):
                    self.interface("Request", path).Close(timeout=1)
                raise RuntimeError("Screen sharing timed out.")
            code, result = answers[0]
            if code:
                raise RuntimeError("Screen sharing was canceled or denied.")
            return result
        finally:
            match.remove()

    @contextmanager
    def session(self, pointer):
        cast = self.interface("ScreenCast")
        owner = self.interface("RemoteDesktop") if pointer else cast
        token = "harness_" + uuid4().hex
        result = self.request(owner.CreateSession, session_handle_token=token)
        if result.get("session_handle") != f"{_PATH}/session/{self.sender}/{token}":
            raise RuntimeError("The desktop portal returned an unexpected session.")
        handle = self.dbus.ObjectPath(result["session_handle"])
        uint = self.dbus.UInt32
        try:
            # Persistence defaults to zero. Never supply or store a restore token.
            if pointer:
                self.request(owner.SelectDevices, handle, types=uint(_POINTER))
            self.request(cast.SelectSources, handle, types=uint(_MONITOR),
                         multiple=False, cursor_mode=uint(_EMBEDDED_CURSOR))
            grant = self.request(owner.Start, handle, "")
            node, serial, logical = _stream(grant, pointer)
            opts = self.dbus.Dictionary({}, signature="sv")

            def move(x, y):
                owner.NotifyPointerMotionAbsolute(handle, opts, uint(node), x, y, timeout=1)

            def button(state):
                owner.NotifyPointerButton(handle, opts, _BTN_LEFT, uint(state), timeout=1)

            remote = cast.OpenPipeWireRemote(handle, opts, timeout=3)
            fd = remote.take()
            try:
                yield fd, node, serial, logical, move, button
            finally:
                os.close(fd)
        finally:
            with suppress(self.dbus.DBusException):
                self.interface("Session", handle).Close(timeout=1)


@contextmanager
def _frames(gst, fd, node, serial):
    # Only the portal's scoped PipeWire remote is visible. Keep a single
    # recent frame even when the desktop has stopped repainting.
    pipeline = gst.parse_launch(
        "pipewiresrc name=source keepalive-time=150 ! "
        "queue max-size-buffers=1 leaky=downstream ! videoconvert ! "
        f"video/x-raw,format=RGB,width=[1,{_MAX_SIDE}],height=[1,{_MAX_SIDE}] ! "
        "pngenc compression-level=1 ! appsink name=frames sync=false drop=true max-buffers=1")
    source = pipeline.get_by_name("source")
    sink = pipeline.get_by_name("frames")
    source.set_property("fd", fd)
    if serial:
        source.set_property("target-object", str(int(serial)))
    else:
        source.set_property("path", str(int(node)))

    def frame():
        sample = sink.emit("try-pull-sample", 4 * gst.SECOND)
        if sample is None:
            raise RuntimeError("No screen image arrived from PipeWire.")
        caps = sample.get_caps().get_structure(0)
        pixels = caps.get_value("width"), caps.get_value("height")
        buffer = sample.get_buffer()
        size = buffer.get_size()
        if not 0 < size <= 12 * 1024**2:
            raise RuntimeError("The screen image is empty or too large.")
        return pixels, buffer.extract_dup(0, size)

    try:
        if pipeline.set_state(gst.State.PLAYING) == gst.StateChangeReturn.FAILURE:
            raise RuntimeError("Could not start the screen stream.")
        yield frame
    finally:
        pipeline.set_state(gst.State.NULL)


def perform(action, points, report):
    """Return one PNG in memory. Run in a dedicated local worker process."""
    _validate(action, points)
    try:
        import dbus
        import gi
        from dbus.mainloop.glib import DBusGMainLoop
        gi.require_version("Gst", "1.0")
        from gi.repository import GLib, Gst
    except (ImportError, ValueError):
        raise RuntimeError("Desktop access requires D-Bus and GStreamer on the guest.") from None

    report("Waiting for permission to share one monitor…")
    try:
        Gst.init(None)
        bus = dbus.SessionBus(private=True, mainloop=DBusGMainLoop())
        try:
            with _Portal(bus, dbus, GLib).session(action != "capture") as session:
                fd, node, serial, logical, move, button = session
                report("Reading the shared monitor…")
                time.sleep(0.25)  # Let the consent dialog finish closing.
                with _frames(Gst, fd, node, serial) as frame:
                    pixels, png = frame()
                    if action == "capture":
                        return png
                    report("Sending one pointer action…")
                    _gesture(action, points, pixels, logical, move, button)
                    report("Reading the screen after the action…")
                    time.sleep(0.3)
                    frame()  # Discard any queued frame from before the release.
                    return frame()[1]
        finally:
            bus.close()
    except (dbus.DBusException, GLib.Error, OSError):
        raise RuntimeError("The desktop portal or PipeWire connection failed. Check the guest display.") from None
