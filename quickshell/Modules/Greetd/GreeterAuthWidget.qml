pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Services.Greetd
import qs.Common
import qs.DCommon.Common as DC
import qs.DCommon.Widgets
import qs.Services
import qs.Widgets
import qs.DCommon.Session

Item {
    id: root

    property var instanceData: null
    property var lockHost: null
    readonly property var host: lockHost
    readonly property var cfg: instanceData?.config ?? ({})
    readonly property string style: cfg.style ?? "pill"
    readonly property bool pickerPhase: host?.showUserPicker ?? false
    // The ring hosts neither the user picker nor the username field, so those phases keep the pill.
    readonly property bool ring: style === "ring" && !pickerPhase && GreeterState.showPasswordInput
    readonly property bool contained: pickerPhase || style === "pill" || style === "expressive" || (style === "ring" && !ring)
    readonly property bool dots: !pickerPhase && style === "dots"
    readonly property bool morph: !pickerPhase && style === "expressive"
    readonly property bool minimal: !pickerPhase && style === "minimal"
    readonly property string profileVisibility: cfg.profileVisibility ?? (cfg.showProfileImage === false ? "never" : "always")
    readonly property string passwordVisibility: cfg.passwordVisibility ?? (cfg.showPasswordField === false ? "typing" : "always")
    readonly property bool externalAuthInProgress: root.host?.externalAuthInProgress ?? false
    readonly property bool canTriggerExternalAuth: GreeterState.showPasswordInput && (root.host?.greeterExternalAuthAvailable ?? false) && !externalAuthInProgress && (Greetd.state === GreetdState.Inactive || GreeterState.pendingPasswordResponse) && !GreeterState.unlocking
    readonly property string externalAuthIconName: root.host?.greeterPamHasFprint ? "fingerprint" : (root.host?.greeterPamHasFaceAuth ? "face" : "key")
    readonly property bool authenticating: Greetd.state !== GreetdState.Inactive && ((!GreeterState.awaitingExternalAuth && !GreeterState.pendingPasswordResponse) || GreeterState.passwordSubmitRequested)
    readonly property bool failed: GreeterState.pamState !== ""
    readonly property bool inputVisible: !GreeterState.showPasswordInput || passwordVisibility !== "typing" || GreeterState.passwordBuffer.length > 0 || authenticating || GreeterState.unlocking || failed
    readonly property bool pickerAvailable: host?.pickerAvailable ?? false
    // The synced visibility wins; with the avatar hidden, Escape on an empty password returns to the user list.
    readonly property bool showProfileImage: profileVisibility === "always" || (profileVisibility === "typing" && GreeterState.showPasswordInput && inputVisible)
    readonly property var morphShapes: ["cookie4", "clover4", "sunny", "cookie9", "softBurst", "pentagon", "oval", "cookie6"]
    readonly property string morphShape: morphShapes[GreeterState.passwordBuffer.length % morphShapes.length]
    readonly property color accentColor: Theme.primary
    readonly property color plainColor: Theme.lockScreenContentColor
    readonly property Item inputItem: inputField
    readonly property real ringSize: LockMetrics.fieldHeight * 2.5
    readonly property real ringStroke: Theme.spacingS
    readonly property real minWidth: ring ? ringSize : LockMetrics.fieldWidth / 2
    readonly property real minHeight: implicitHeight
    readonly property bool resizable: true
    readonly property string profileImageSource: {
        const displayUser = GreeterState.username || (host?.pickerThemeUsername ?? "");
        if (!displayUser)
            return "";
        const cachedPath = GreeterUsersService.profileImagePath(displayUser);
        return cachedPath ? host.encodeFileUrl(cachedPath) : "";
    }
    property int typedCount: 0
    property real keyAngle: 0

    implicitWidth: ring ? ringSize : Math.min(LockMetrics.passwordRowWidth, (host?.width ?? LockMetrics.passwordRowWidth) - Theme.spacingXL * 2)
    implicitHeight: authColumn.implicitHeight

    function clearInput() {
        inputField.syncingFromState = true;
        inputField.text = "";
        inputField.syncingFromState = false;
    }

    function focusInput() {
        inputField.forceActiveFocus();
    }

    onLockHostChanged: {
        if (!lockHost)
            return;
        lockHost.authWidget = root;
        if (lockHost.isPrimaryScreen && !lockHost.powerMenuVisible)
            inputField.forceActiveFocus();
    }

    Component.onDestruction: {
        if (lockHost && lockHost.authWidget === root)
            lockHost.authWidget = null;
    }

    Connections {
        target: GreeterState

        function onPamStateChanged() {
            if (GreeterState.pamState !== "")
                errorShake.restart();
        }

        function onPasswordBufferChanged() {
            if (GreeterState.showPasswordInput && inputField.text !== GreeterState.passwordBuffer) {
                inputField.syncingFromState = true;
                inputField.text = GreeterState.passwordBuffer;
                inputField.syncingFromState = false;
            }
            const grew = GreeterState.passwordBuffer.length > root.typedCount;
            root.typedCount = GreeterState.passwordBuffer.length;
            if (!grew)
                return;
            root.keyAngle = (GreeterState.passwordBuffer.length * 137.5) % 360;
            if (root.ring)
                keyPulse.restart();
            if (root.morph)
                morphPulse.restart();
        }
    }

    ColumnLayout {
        id: authColumn

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: root.ring ? 0 : Theme.spacingM

        Item {
            id: ringIndicator

            readonly property color toneColor: root.failed ? Theme.error : root.accentColor
            readonly property real radius: root.ringSize / 2 - root.ringStroke / 2

            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: root.ringSize
            Layout.preferredHeight: root.ringSize
            visible: root.ring
            opacity: root.inputVisible || root.showProfileImage ? 1 : 0
            transform: Translate {
                x: Math.max(-LockMetrics.shakeDistance, Math.min(LockMetrics.shakeDistance, passwordBox.errorOffset))
            }

            Shape {
                anchors.fill: parent
                opacity: root.inputVisible ? 1 : 0
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeColor: {
                        if (root.failed)
                            return Theme.withAlpha(Theme.error, Theme.pendingOpacity);
                        if (root.authenticating)
                            return Theme.withAlpha(root.plainColor, Theme.stateLayerDrag);
                        if (root.externalAuthInProgress)
                            return Theme.withAlpha(root.accentColor, Theme.pendingOpacity);
                        if (GreeterState.passwordBuffer.length === 0)
                            return Theme.withAlpha(root.plainColor, Theme.stateLayerDrag);
                        return Theme.withAlpha(root.accentColor, Theme.pendingOpacity);
                    }
                    strokeWidth: root.ringStroke
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap

                    PathAngleArc {
                        centerX: root.ringSize / 2
                        centerY: root.ringSize / 2
                        radiusX: ringIndicator.radius
                        radiusY: ringIndicator.radius
                        startAngle: 0
                        sweepAngle: 360
                    }

                    Behavior on strokeColor {
                        ColorAnimation {
                            duration: LockMetrics.effectsDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                        }
                    }
                }
            }

            Shape {
                id: keySegment
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                opacity: 0

                ShapePath {
                    strokeColor: root.accentColor
                    strokeWidth: root.ringStroke
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap

                    PathAngleArc {
                        centerX: root.ringSize / 2
                        centerY: root.ringSize / 2
                        radiusX: ringIndicator.radius
                        radiusY: ringIndicator.radius
                        startAngle: root.keyAngle - 90
                        sweepAngle: 30
                    }
                }

                SequentialAnimation {
                    id: keyPulse
                    PropertyAction {
                        target: keySegment
                        property: "opacity"
                        value: 1
                    }
                    NumberAnimation {
                        target: keySegment
                        property: "opacity"
                        to: 0
                        duration: Theme.expressiveDurations.expressiveSlowEffects
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                    }
                }
            }

            Shape {
                id: verifyArc
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                visible: root.ring && root.authenticating

                ShapePath {
                    strokeColor: root.accentColor
                    strokeWidth: root.ringStroke
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap

                    PathAngleArc {
                        centerX: root.ringSize / 2
                        centerY: root.ringSize / 2
                        radiusX: ringIndicator.radius
                        radiusY: ringIndicator.radius
                        startAngle: -90
                        sweepAngle: 90
                    }
                }

                RotationAnimator on rotation {
                    running: verifyArc.visible
                    loops: Animation.Infinite
                    duration: DC.Anims.durLong
                    from: 0
                    to: 360
                }
            }

            DCircularImage {
                anchors.centerIn: parent
                width: root.ringSize - root.ringStroke * 4
                height: width
                visible: root.showProfileImage
                imageSource: root.profileImageSource
                fallbackIcon: "material:person"
            }

            DIcon {
                anchors.centerIn: parent
                visible: !root.showProfileImage
                name: GreeterState.unlocking ? "lock_open" : (root.externalAuthInProgress ? root.externalAuthIconName : "lock")
                size: Theme.iconSizeLarge
                color: ringIndicator.toneColor
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: root.pickerAvailable ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    if (root.pickerAvailable) {
                        root.host.returnToUserPicker();
                        return;
                    }
                    inputField.forceActiveFocus();
                }
            }
        }

        RowLayout {
            LayoutMirroring.enabled: I18n.isRtl
            LayoutMirroring.childrenInherit: true
            spacing: Theme.spacingM
            Layout.fillWidth: true

            Item {
                Layout.preferredWidth: LockMetrics.avatarSize
                Layout.preferredHeight: LockMetrics.avatarSize
                Layout.alignment: Qt.AlignTop
                visible: root.showProfileImage && !root.ring

                DCircularImage {
                    anchors.fill: parent
                    imageSource: root.profileImageSource
                    fallbackIcon: "material:person"
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.fullRadius(width, height)
                    color: "transparent"
                    border.color: Theme.focusRingColor
                    border.width: (avatarPickerArea.containsMouse || (root.host?.userListOpen ?? false)) && !GreeterState.showPasswordInput ? Theme.focusRingWidth : 0
                    visible: root.pickerAvailable
                    Behavior on border.width {
                        NumberAnimation {
                            duration: LockMetrics.effectsDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                        }
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.fullRadius(width, height)
                    color: Theme.withAlpha(Theme.scrimColor, Theme.scrimAlpha)
                    opacity: ((root.host?.pickerAvailable ?? false) && GreeterState.showPasswordInput && avatarPickerArea.containsMouse) ? 1 : 0
                    visible: opacity > 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: LockMetrics.effectsDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                        }
                    }

                    DIcon {
                        anchors.centerIn: parent
                        name: "switch_account"
                        size: Theme.iconSize
                        color: Theme.lockScreenContentColor
                    }
                }

                MouseArea {
                    id: avatarPickerArea

                    anchors.fill: parent
                    visible: root.host?.pickerAvailable ?? false
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        if (GreeterState.showPasswordInput)
                            root.host.returnToUserPicker();
                        else if (root.host.manualUsernameEntry)
                            root.host.returnToUserListFromManualEntry();
                        else
                            root.host.userListOpen = !root.host.userListOpen;
                    }
                }
            }

            Rectangle {
                id: passwordBox

                property bool showPassword: false
                property real errorOffset: 0
                readonly property bool focusRingShown: inputField.inputFocused && Theme.focusRingWidth > 0

                transform: Translate {
                    x: Math.max(-LockMetrics.shakeDistance, Math.min(LockMetrics.shakeDistance, passwordBox.errorOffset))
                }

                Layout.fillWidth: true
                Layout.preferredHeight: {
                    if (root.ring)
                        return 0;
                    if (root.pickerPhase && (root.host?.userListOpen ?? false))
                        return Math.max(LockMetrics.fieldHeight, userPicker.implicitHeight + Theme.spacingM * 2);
                    return LockMetrics.fieldHeight;
                }

                clip: true
                opacity: root.inputVisible ? 1 : 0
                radius: root.morph ? Theme.cornerRadiusXL : Theme.fullRadius(width, LockMetrics.fieldHeight)
                color: {
                    if (!root.contained)
                        return "transparent";
                    return root.morph ? Theme.chipSurface : Theme.cardSurface;
                }
                border.width: {
                    if (!root.contained)
                        return 0;
                    return focusRingShown ? Math.max(Theme.outlineWidth, Theme.focusRingWidth) : Theme.layerOutlineWidth;
                }
                border.color: focusRingShown ? Theme.focusRingColor : Theme.outlineMedium

                Behavior on opacity {
                    NumberAnimation {
                        duration: LockMetrics.effectsDuration
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                    }
                }

                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    visible: root.minimal
                    height: inputField.inputFocused ? Theme.outlineWidthFocused : Theme.dividerWidth
                    color: {
                        if (root.failed)
                            return Theme.error;
                        return inputField.inputFocused ? root.accentColor : Theme.withAlpha(root.plainColor, Theme.pendingOpacity);
                    }

                    Behavior on color {
                        ColorAnimation {
                            duration: LockMetrics.effectsDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                        }
                    }
                }

                GreeterUserPicker {
                    id: userPicker

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: (root.host?.userListOpen ?? false) ? undefined : parent.verticalCenter
                    anchors.top: (root.host?.userListOpen ?? false) ? parent.top : undefined
                    anchors.margins: Theme.spacingM
                    maxExpandedHeight: root.host?.userPickerMaxHeight ?? 400
                    visible: root.pickerPhase && !GreeterState.showPasswordInput
                    expanded: root.host?.userListOpen ?? false
                    autoLoginVisible: root.host?.autoLoginAvailable ?? false
                    autoLoginChecked: root.host?.autoLoginOnSuccess ?? false
                    manualEntryVisible: true
                    onUserSelected: username => root.host.selectUser(username)
                    onToggleRequested: root.host.userListOpen = !root.host.userListOpen
                    onAutoLoginToggled: root.host.autoLoginOnSuccess = !root.host.autoLoginOnSuccess
                    onManualEntryRequested: root.host.enterManualUsernameEntry()
                }

                Item {
                    id: lockIconContainer
                    anchors.left: parent.left
                    anchors.leftMargin: root.morph ? Theme.spacingS : Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.pickerPhase && !root.dots && !root.ring && !root.minimal
                    width: !visible ? 0 : (root.morph ? LockMetrics.fieldHeight - Theme.spacingS * 2 : Theme.iconSizeSmall)
                    height: root.morph ? width : Theme.iconSizeSmall

                    DMaterialShape {
                        id: morphContainer
                        anchors.fill: parent
                        visible: root.morph
                        shape: root.morphShape
                        color: root.failed ? Theme.errorContainer : Theme.primaryContainer

                        SequentialAnimation {
                            id: morphPulse
                            NumberAnimation {
                                target: morphContainer
                                property: "scale"
                                to: 1.15
                                duration: LockMetrics.shakeDuration / 2
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
                            }
                            NumberAnimation {
                                target: morphContainer
                                property: "scale"
                                to: 1
                                duration: LockMetrics.shakeDuration
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Theme.expressiveCurves.expressiveDefaultSpatial
                            }
                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: LockMetrics.effectsDuration
                                easing.type: Easing.BezierSpline
                                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                            }
                        }
                    }

                    DLoadingIndicator {
                        anchors.centerIn: parent
                        size: parent.width
                        contained: true
                        visible: root.morph && root.authenticating
                        running: visible
                    }

                    DIcon {
                        id: lockIcon
                        anchors.centerIn: parent
                        visible: !(root.morph && root.authenticating)
                        name: {
                            if (!GreeterState.showPasswordInput)
                                return "person";
                            if (root.externalAuthInProgress)
                                return root.externalAuthIconName;
                            return "lock";
                        }
                        size: Theme.iconSizeSmall
                        color: {
                            if (root.morph)
                                return root.failed ? Theme.onErrorContainer : Theme.onPrimaryContainer;
                            if (root.externalAuthInProgress || inputField.inputFocused)
                                return root.accentColor;
                            return root.contained ? Theme.surfaceVariantText : Theme.withAlpha(root.plainColor, Theme.pendingOpacity);
                        }
                    }
                }

                DTextField {
                    id: inputField

                    property bool syncingFromState: false
                    readonly property bool masked: GreeterState.showPasswordInput && !passwordBox.showPassword
                    readonly property bool dotted: root.dots && masked
                    readonly property bool tabStartsExternalAuth: text.length === 0 && root.canTriggerExternalAuth

                    anchors.left: placeholder.left
                    anchors.leftMargin: -contentPadding
                    anchors.right: placeholder.right
                    anchors.rightMargin: -contentPadding
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    color: "transparent"
                    border.width: 0
                    enabled: !root.pickerPhase || GreeterState.showPasswordInput
                    opacity: root.pickerPhase && !GreeterState.showPasswordInput ? 0 : 1
                    focus: !root.pickerPhase || GreeterState.showPasswordInput
                    echoMode: masked ? TextInput.Password : TextInput.Normal
                    textColor: {
                        if (dotted)
                            return root.failed ? Theme.error : root.accentColor;
                        return root.contained ? Theme.surfaceText : root.plainColor;
                    }
                    font.family: masked ? DC.Fonts.sans : Theme.fontFamily
                    font.pixelSize: masked ? (root.contained ? Theme.fontSizeLarge : Theme.fontSizeXLarge) : Theme.fontSizeMedium
                    font.letterSpacing: dotted ? Theme.spacingXS : 0
                    keyNavigationTab: tabStartsExternalAuth ? null : (virtualKeyboardButton.visible ? virtualKeyboardButton : (root.host?.sessionDropdownItem ?? inputField))
                    keyNavigationBacktab: root.host?.sessionDropdownItem ?? inputField
                    keyForwardTargets: [inputKeyHandler]

                    Item {
                        id: inputKeyHandler

                        Keys.onPressed: event => {
                            event.accepted = false;
                            if (event.key === Qt.Key_Tab && inputField.tabStartsExternalAuth && !(event.modifiers & (Qt.ShiftModifier | Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                                root.host.startAuthSession(false);
                                event.accepted = true;
                                return;
                            }
                            if (event.key !== Qt.Key_Escape || !GreeterState.showPasswordInput)
                                return;
                            if (inputField.text.length > 0) {
                                root.clearInput();
                                GreeterState.passwordBuffer = "";
                                GreeterState.passwordSubmitRequested = false;
                                event.accepted = true;
                                return;
                            }
                            if (root.pickerAvailable && !GreeterState.unlocking) {
                                root.host.returnToUserPicker();
                                event.accepted = true;
                            }
                        }
                    }

                    onTextChanged: {
                        if (syncingFromState)
                            return;
                        if (GreeterState.showPasswordInput) {
                            GreeterState.passwordBuffer = text;
                            if (!text || text.length === 0)
                                GreeterState.passwordSubmitRequested = false;
                        } else {
                            GreeterState.usernameInput = text;
                        }
                    }
                    onAccepted: {
                        if (GreeterState.showPasswordInput) {
                            root.host.startAuthSession(true);
                            return;
                        }
                        if (!text.trim())
                            return;
                        root.host.submitUsername(text);
                        root.clearInput();
                    }

                    Component.onCompleted: {
                        syncingFromState = true;
                        text = GreeterState.showPasswordInput ? GreeterState.passwordBuffer : GreeterState.usernameInput;
                        syncingFromState = false;
                    }
                    onVisibleChanged: {
                        if (visible && root.host?.isPrimaryScreen && !root.host.powerMenuVisible)
                            forceActiveFocus();
                    }
                }

                KeyboardController {
                    id: keyboardController
                    target: inputField
                    rootObject: root.host
                    expressive: true
                }

                StyledText {
                    id: placeholder

                    anchors.left: lockIconContainer.right
                    anchors.leftMargin: root.minimal || root.dots ? 0 : Theme.spacingM
                    anchors.right: (GreeterState.showPasswordInput && revealButton.visible ? revealButton.left : (externalAuthButton.visible ? externalAuthButton.left : (virtualKeyboardButton.visible ? virtualKeyboardButton.left : (enterButton.visible ? enterButton.left : parent.right))))
                    anchors.rightMargin: Theme.spacingXXS
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !root.dots
                    text: {
                        if (GreeterState.unlocking)
                            return I18n.tr("Logging in...");
                        if (root.authenticating)
                            return I18n.tr("Authenticating...");
                        if (GreeterState.showPasswordInput) {
                            if (root.passwordVisibility !== "always")
                                return "";
                            return GreeterState.authPromptText || I18n.tr("Password...");
                        }
                        if (root.pickerPhase)
                            return "";
                        return I18n.tr("Username...");
                    }
                    color: {
                        if (GreeterState.unlocking || root.authenticating)
                            return root.accentColor;
                        return root.contained ? Theme.outline : Theme.withAlpha(root.plainColor, Theme.pendingOpacity);
                    }
                    font.pixelSize: Theme.fontSizeMedium
                    elide: Text.ElideRight
                    wrapMode: Text.NoWrap
                    opacity: (GreeterState.showPasswordInput ? GreeterState.passwordBuffer.length === 0 : (root.pickerPhase ? false : GreeterState.usernameInput.length === 0)) ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: LockMetrics.effectsDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                        }
                    }

                    Behavior on color {
                        ColorAnimation {
                            duration: LockMetrics.effectsDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                        }
                    }
                }

                Rectangle {
                    anchors.left: placeholder.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.iconSizeSmall
                    height: width
                    radius: Theme.fullRadius(width, height)
                    color: "transparent"
                    border.width: Theme.outlineWidthFocused
                    border.color: Theme.withAlpha(root.plainColor, Theme.pendingOpacity)
                    scale: 0.8
                    visible: inputField.dotted && inputField.text.length === 0
                }

                LockActionButton {
                    id: revealButton

                    focusPolicy: Qt.NoFocus
                    Accessible.name: passwordBox.showPassword ? I18n.tr("Hide password") : I18n.tr("Show password")

                    anchors.right: externalAuthButton.visible ? externalAuthButton.left : (virtualKeyboardButton.visible ? virtualKeyboardButton.left : (enterButton.visible ? enterButton.left : parent.right))
                    anchors.rightMargin: 0
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: passwordBox.showPassword ? "visibility_off" : "visibility"
                    buttonSize: Theme.buttonHeightXS
                    visible: !root.minimal && GreeterState.showPasswordInput && GreeterState.passwordBuffer.length > 0 && !root.authenticating && !GreeterState.unlocking
                    enabled: visible
                    onClicked: passwordBox.showPassword = !passwordBox.showPassword
                }

                LockActionButton {
                    id: externalAuthButton

                    focusPolicy: Qt.NoFocus
                    activeFocusOnTab: false
                    tooltipText: {
                        if (GreeterState.externalAuthFallback) {
                            if (root.host?.greeterPamHasFprint)
                                return I18n.tr("Retry fingerprint", "greeter button tooltip to restart fingerprint authentication");
                            if (root.host?.greeterPamHasFaceAuth)
                                return I18n.tr("Retry face recognition", "greeter button tooltip to restart face authentication");
                            return I18n.tr("Retry security key", "greeter button tooltip to restart security key authentication");
                        }
                        return root.host?.greeterPamHasFprint ? I18n.tr("Fingerprint") : (root.host?.greeterPamHasFaceAuth ? I18n.tr("Face recognition") : I18n.tr("Security key"));
                    }

                    anchors.right: virtualKeyboardButton.visible ? virtualKeyboardButton.left : (enterButton.visible ? enterButton.left : parent.right)
                    anchors.rightMargin: 0
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: root.externalAuthIconName
                    iconColor: GreeterState.externalAuthFallback ? root.accentColor : Theme.surfaceVariantText
                    buttonSize: Theme.buttonHeightXS
                    visible: root.canTriggerExternalAuth && GreeterState.passwordBuffer.length === 0 && !root.authenticating
                    enabled: visible
                    onClicked: {
                        root.host.startAuthSession(false);
                        root.focusInput();
                    }
                }

                LockActionButton {
                    id: virtualKeyboardButton

                    Accessible.name: I18n.tr("Keyboard")
                    KeyNavigation.tab: root.host?.sessionDropdownItem ?? inputField
                    KeyNavigation.backtab: inputField
                    Keys.onEscapePressed: {
                        keyboardController.hide();
                        inputField.forceActiveFocus();
                    }

                    anchors.right: enterButton.visible ? enterButton.left : parent.right
                    anchors.rightMargin: enterButton.visible ? 0 : Theme.spacingS
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: "keyboard"
                    buttonSize: Theme.buttonHeightXS
                    visible: !root.minimal && !root.authenticating && !GreeterState.unlocking && (!root.pickerPhase || GreeterState.showPasswordInput)
                    enabled: visible
                    onClicked: {
                        if (keyboardController.isKeyboardActive)
                            keyboardController.hide();
                        else
                            keyboardController.show();
                    }
                }

                DLoadingIndicator {
                    anchors.right: enterButton.visible ? enterButton.left : parent.right
                    anchors.rightMargin: Theme.spacingM
                    anchors.verticalCenter: parent.verticalCenter
                    size: Theme.iconSize
                    color: root.accentColor
                    visible: !root.morph && root.authenticating && !GreeterState.unlocking
                    running: visible
                }

                LockActionButton {
                    id: enterButton

                    focusPolicy: Qt.NoFocus
                    Accessible.name: I18n.tr("Login")

                    anchors.right: parent.right
                    anchors.rightMargin: Theme.spacingXXS
                    anchors.verticalCenter: parent.verticalCenter
                    iconName: "keyboard_return"
                    buttonSize: Theme.buttonHeightXS
                    visible: !root.minimal && !root.authenticating && !GreeterState.unlocking && (!root.pickerPhase || GreeterState.showPasswordInput)
                    onClicked: {
                        if (GreeterState.showPasswordInput) {
                            root.host.startAuthSession(true);
                            return;
                        }
                        if (!inputField.text.trim())
                            return;
                        root.host.submitUsername(inputField.text);
                        root.clearInput();
                    }

                    Behavior on opacity {
                        NumberAnimation {
                            duration: LockMetrics.effectsDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                        }
                    }
                }

                Behavior on border.color {
                    ColorAnimation {
                        duration: LockMetrics.effectsDuration
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                    }
                }

                Behavior on Layout.preferredHeight {
                    NumberAnimation {
                        duration: LockMetrics.effectsDuration
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
                    }
                }
            }
        }
    }

    Item {
        id: accountSwitchLink

        anchors.top: authColumn.bottom
        anchors.topMargin: visible ? authColumn.spacing : 0
        anchors.left: parent.left
        anchors.right: parent.right
        height: visible ? Theme.buttonHeightXS : 0
        visible: root.host?.showAccountSwitchLink ?? false

        StyledText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: I18n.tr("Back to user list", "greeter link to return from manual username entry to user picker")
            color: Theme.primary
            font.pixelSize: Theme.fontSizeSmall
            font.underline: accountSwitchMouse.containsMouse
        }

        MouseArea {
            id: accountSwitchMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.host.returnToUserListFromManualEntry()
        }
    }

    StyledText {
        anchors.top: accountSwitchLink.bottom
        anchors.topMargin: Theme.spacingS
        anchors.left: parent.left
        anchors.right: parent.right
        text: root.host?.authDisplayMessage ?? ""
        color: (root.host?.authDisplayMessageIsError ?? (GreeterState.authFeedbackMessage !== "")) ? Theme.error : Theme.lockScreenContentColor
        font.pixelSize: Theme.fontSizeSmall
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
        opacity: text !== "" ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: LockMetrics.effectsDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
            }
        }
    }

    SequentialAnimation {
        id: errorShake

        NumberAnimation {
            target: passwordBox
            property: "errorOffset"
            to: LockMetrics.shakeDistance
            duration: LockMetrics.shakeDuration / 3
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
        }
        NumberAnimation {
            target: passwordBox
            property: "errorOffset"
            to: -LockMetrics.shakeDistance
            duration: LockMetrics.shakeDuration / 3
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
        }
        NumberAnimation {
            target: passwordBox
            property: "errorOffset"
            to: 0
            duration: LockMetrics.shakeDuration / 3
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.expressiveCurves.expressiveFastSpatial
        }
    }
}
