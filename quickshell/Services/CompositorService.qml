pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.I3
import qs.Services

Singleton {
    id: root
    readonly property var log: Log.scoped("CompositorService")

    readonly property string niriSocket: Quickshell.env("NIRI_SOCKET") ?? ""
    readonly property string hyprlandSignature: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? ""
    readonly property string desktop: (Quickshell.env("XDG_CURRENT_DESKTOP") ?? "").split(":")[0].toLowerCase()

    readonly property bool isNiri: niriSocket.length > 0 || desktop === "niri"
    readonly property bool isHyprland: !isNiri && (hyprlandSignature.length > 0 || desktop === "hyprland")
    readonly property bool isSwayLike: !isNiri && !isHyprland && [Quickshell.env("SWAYSOCK"), Quickshell.env("MIRACLESOCK")].some(socket => !!socket)

    function powerOffMonitors() {
        if (isNiri)
            return NiriService.powerOffMonitors();
        if (isHyprland)
            return Hyprland.dispatch(`hl.dsp.dpms({ action = "disable" })`);
        if (isSwayLike)
            return I3.dispatch("output * dpms off");
        log.warn("Cannot power off monitors, unsupported compositor");
    }

    function powerOnMonitors() {
        if (isNiri)
            return NiriService.powerOnMonitors();
        if (isHyprland)
            return Hyprland.dispatch(`hl.dsp.dpms({ action = "enable" })`);
        if (isSwayLike)
            return I3.dispatch("output * dpms on");
        log.warn("Cannot power on monitors, unsupported compositor");
    }
}
