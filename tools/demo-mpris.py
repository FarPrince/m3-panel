#!/usr/bin/env python3
"""A pretend media player for screenshots: publishes org.mpris.MediaPlayer2.demo
on whatever session bus it is started on (check.sh uses its private one) with an
invented track and a generated cover. Usage: demo-mpris.py <cover.png>"""
import sys
import dbus, dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

DBusGMainLoop(set_as_default=True)
cover = sys.argv[1] if len(sys.argv) > 1 else ""
bus = dbus.SessionBus()
name = dbus.service.BusName("org.mpris.MediaPlayer2.demo", bus)
ROOT, PLAYER = "org.mpris.MediaPlayer2", "org.mpris.MediaPlayer2.Player"

class Demo(dbus.service.Object):
    props = {
        ROOT: {"Identity": "Demo Player", "CanQuit": True, "CanRaise": True, "HasTrackList": False,
               "DesktopEntry": "demo-player", "SupportedUriSchemes": dbus.Array([], signature="s"),
               "SupportedMimeTypes": dbus.Array([], signature="s")},
        PLAYER: {"PlaybackStatus": "Playing", "LoopStatus": "None", "Rate": 1.0, "Shuffle": False,
                 "Volume": 1.0, "Position": dbus.Int64(83_000_000), "MinimumRate": 1.0, "MaximumRate": 1.0,
                 "CanGoNext": True, "CanGoPrevious": True, "CanPlay": True, "CanPause": True,
                 "CanSeek": True, "CanControl": True,
                 "Metadata": dbus.Dictionary({
                     "mpris:trackid": dbus.ObjectPath("/demo/1"),
                     "mpris:length": dbus.Int64(214_000_000),
                     "mpris:artUrl": "file://" + cover,
                     "xesam:title": "Paper Boats", "xesam:artist": dbus.Array(["The Sample Band"], signature="s"),
                     "xesam:album": "Made-Up Hours"}, signature="sv")},
    }
    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="ss", out_signature="v")
    def Get(self, i, p): return self.props[i][p]
    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="s", out_signature="a{sv}")
    def GetAll(self, i): return self.props[i]
    @dbus.service.method("org.freedesktop.DBus.Properties", in_signature="ssv")
    def Set(self, i, p, v): self.props[i][p] = v
    for m in ("Raise", "Quit"):
        locals()[m] = dbus.service.method(ROOT)(lambda self: None)
    for m in ("Next", "Previous", "Pause", "PlayPause", "Stop", "Play"):
        locals()[m] = dbus.service.method(PLAYER)(lambda self: None)
    @dbus.service.signal("org.freedesktop.DBus.Properties", signature="sa{sv}as")
    def PropertiesChanged(self, interface, changed, invalidated): pass
    @dbus.service.method(PLAYER, in_signature="x")
    def Seek(self, o): pass
    @dbus.service.method(PLAYER, in_signature="ox")
    def SetPosition(self, t, p): pass

player = Demo(bus, "/org/mpris/MediaPlayer2")

def announce():
    # Players announce their track once they are up; some hosts only read it then.
    player.PropertiesChanged(PLAYER, {"Metadata": Demo.props[PLAYER]["Metadata"], "PlaybackStatus": "Playing"}, [])
    return False

GLib.timeout_add(1500, announce)
GLib.MainLoop().run()
