import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services

Scope {
    id: root

    readonly property bool onBattery: BatteryService.batteryAvailable && !BatteryService.isPluggedIn
    readonly property int lockedTimeout: onBattery ? SettingsData.batteryPostLockMonitorTimeout : SettingsData.acPostLockMonitorTimeout
    readonly property int sessionTimeout: onBattery ? SettingsData.batteryMonitorTimeout : SettingsData.acMonitorTimeout
    readonly property int monitorTimeout: lockedTimeout > 0 ? lockedTimeout : sessionTimeout
    property bool monitorsOff: false

    IdleMonitor {
        enabled: root.monitorTimeout > 0
        timeout: Math.max(1, root.monitorTimeout)
        onIsIdleChanged: {
            if (isIdle) {
                root.monitorsOff = true;
                CompositorService.powerOffMonitors();
                return;
            }
            if (!root.monitorsOff)
                return;
            root.monitorsOff = false;
            CompositorService.powerOnMonitors();
        }
    }
}
