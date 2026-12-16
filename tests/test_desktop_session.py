"""Exercise portal consent and pointer events without a display or session bus."""

import sys
import unittest
from contextlib import nullcontext
from types import SimpleNamespace
from unittest.mock import Mock, call, patch

from live import desktop_session as desktop


class DesktopSessionTest(unittest.TestCase):
    def setUp(self):
        self.bus = Mock()
        self.bus.get_unique_name.return_value = ":1.43"
        self.dbus = SimpleNamespace(
            SessionBus=Mock(return_value=self.bus), DBusException=OSError,
            Dictionary=lambda data, signature: dict(data), UInt32=int, ObjectPath=str)
        self.glib = Mock(Error=OSError)
        self.enterContext(patch.dict(sys.modules, {
            "dbus": self.dbus, "dbus.mainloop.glib": Mock(), "gi": Mock(),
            "gi.repository": SimpleNamespace(GLib=self.glib, Gst=Mock()),
        }))
        self.enterContext(patch.object(desktop.time, "sleep"))
        self.close = self.enterContext(patch.object(desktop.os, "close"))
        self.frame = Mock(side_effect=[((1280, 800), img) for img in (b"initial", b"queued", b"final")])
        self.frames = self.enterContext(patch.object(desktop, "_frames", return_value=nullcontext(self.frame)))
        self.cast, self.remote, self.session, self.request = Mock(), Mock(), Mock(), Mock()
        self.cast.OpenPipeWireRemote.return_value.take.return_value = 31
        interfaces = {"ScreenCast": self.cast, "RemoteDesktop": self.remote,
                      "Session": self.session, "Request": self.request}
        self.dbus.Interface = lambda obj, name: interfaces[name.split(".")[-1]]
        self.props = {"source_type": 1, "size": (640, 400), "position": (640, 0)}
        self.grant = {"streams": [(45, self.props)], "devices": 2}
        self.response = 0

        def complete(*args, timeout):
            options = args[-1]
            callback, = self.bus.add_signal_receiver.call_args.args
            token = options.get("session_handle_token")
            if token:
                self.handle = f"/org/freedesktop/portal/desktop/session/1_43/{token}"
                callback(0, {"session_handle": self.handle})
            elif len(args) == 3:
                if self.response is not None:
                    callback(self.response, self.grant)
            else:
                callback(0, {})
            path = "/org/freedesktop/portal/desktop/request/1_43/" + options["handle_token"]
            subscription = self.bus.add_signal_receiver.call_args.kwargs
            self.assertEqual(subscription["path"], path)
            self.assertEqual(subscription["bus_name"], "org.freedesktop.portal.Desktop")
            return path

        for method in (self.cast.CreateSession, self.remote.CreateSession, self.cast.SelectSources,
                       self.remote.SelectDevices, self.cast.Start, self.remote.Start):
            method.side_effect = complete

    def test_bad_commands_never_open_a_session(self):
        for action, points in (("press", ()), ("drag", (4, 5)), ("drag", (2, 1, 2, 1)),
                               ("click", (True, 4)), ("move", (2.1, 3)), ("move", (0, -1)),
                               ("click", [1, 2]), ("move", (8192, 1)), ("capture", (1, 1))):
            with self.subTest(action=action, points=points), self.assertRaises(ValueError):
                desktop.perform(action, points, Mock())
        self.dbus.SessionBus.assert_not_called()

    def test_capture_never_requests_input_access(self):
        self.grant.pop("devices")
        self.assertEqual(desktop.perform("capture", (), Mock()), b"initial")
        self.assertEqual(self.remote.method_calls, [])
        self.cast.Start.assert_called_once()
        self.session.Close.assert_called_once()
        self.close.assert_called_once_with(31)
        self.bus.close.assert_called_once()

    def test_click_requests_only_pointer_and_one_monitor_then_returns_new_frame(self):
        self.assertEqual(desktop.perform("click", (100, 200), Mock()), b"final")
        devices = self.remote.SelectDevices.call_args.args[1]
        self.assertEqual(devices["types"], 2)
        sources = self.cast.SelectSources.call_args.args[1]
        self.assertEqual(sources["types"], 1)
        self.assertFalse(sources["multiple"])
        for options in (devices, sources):
            self.assertFalse(options.get("persist_mode"))
            self.assertNotIn("restore_token", options)
        self.cast.Start.assert_not_called()
        self.remote.Start.assert_called_once()
        self.frames.assert_called_once()
        self.remote.NotifyPointerMotionAbsolute.assert_called_once_with(
            self.handle, {}, 45, 50.25, 100.25, timeout=1)
        self.assertEqual(self.remote.NotifyPointerButton.call_args_list, [
            call(self.handle, {}, 0x110, state, timeout=1) for state in (1, 0)])
        self.session.Close.assert_called_once()

    def test_move_never_presses_a_button(self):
        desktop.perform("move", (1279, 799), Mock())
        self.remote.NotifyPointerMotionAbsolute.assert_called_once()
        self.remote.NotifyPointerButton.assert_not_called()

    def test_denial_timeout_or_unexpected_grants_never_touch_screen(self):
        for response, attrs in ((1, {}), (None, {}), (0, {"devices": 3}), (0, {"devices": 0}),
                                (0, {"streams": []}), (0, {"streams": self.grant["streams"] * 2}),
                                (0, {"clipboard_enabled": True}), (0, {"restore_token": "saved"})):
            self.response = response
            with self.subTest(response=response, attrs=attrs), patch.dict(self.grant, attrs):
                self.session.Close.reset_mock()
                with self.assertRaises(RuntimeError):
                    desktop.perform("click", (0, 0), Mock())
                self.session.Close.assert_called_once()
        self.request.Close.assert_called_once()
        self.cast.OpenPipeWireRemote.assert_not_called()
        self.remote.NotifyPointerMotionAbsolute.assert_not_called()

    def test_rejects_windows_regions_and_unmappable_monitors(self):
        for attrs in ({"source_type": 2}, {"position": ()}, {"size": (0, 20)}):
            with patch.dict(self.props, attrs), self.assertRaises(RuntimeError):
                desktop.perform("move", (1, 2), Mock())
        self.cast.OpenPipeWireRemote.assert_not_called()

    def test_validates_drag_endpoint_before_moving(self):
        with self.assertRaises(ValueError):
            desktop.perform("drag", (0, 0, 20, 800), Mock())
        self.remote.NotifyPointerMotionAbsolute.assert_not_called()
        self.remote.NotifyPointerButton.assert_not_called()
        self.session.Close.assert_called_once()

    def test_drag_eases_in_and_out_between_requested_points(self):
        desktop.perform("drag", (0, 30, 600, 30), Mock())
        xs = [event.args[3] for event in self.remote.NotifyPointerMotionAbsolute.call_args_list]
        self.assertGreater(len(xs), 10)
        self.assertEqual(xs, sorted(xs))
        self.assertEqual((xs[0], xs[-1]), (0.25, 300.25))
        self.assertLess(xs[1] - xs[0], xs[15] - xs[14])
        self.assertLess(xs[-1] - xs[-2], xs[15] - xs[14])
        self.assertEqual([event.args[3] for event in self.remote.NotifyPointerButton.call_args_list], [1, 0])

    def test_interrupted_drag_releases_button_and_session(self):
        self.remote.NotifyPointerMotionAbsolute.side_effect = [None, RuntimeError("Stopped")]
        with self.assertRaisesRegex(RuntimeError, "Stopped"):
            desktop.perform("drag", (7, 4, 15, 21), Mock())
        self.assertEqual([event.args[3] for event in self.remote.NotifyPointerButton.call_args_list], [1, 0])
        self.close.assert_called_once_with(31)
        self.session.Close.assert_called_once()
        self.bus.close.assert_called_once()
