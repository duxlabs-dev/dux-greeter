import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Greetd
import qs.Common
import qs.Services
import qs.Widgets
import qs.DCommon.Session
import "../../DCommon/Common/LayoutCodes.js" as LayoutCodes

Item {
    id: root

    readonly property var log: Log.scoped("GreeterContent")

    function encodeFileUrl(path) {
        if (!path)
            return "";
        return "file://" + path.split('/').map(s => encodeURIComponent(s)).join('/');
    }

    property Item authWidget: null
    property Item sessionDropdownItem: null
    readonly property bool powerMenuVisible: powerMenu.isVisible

    function clearInput() {
        authWidget?.clearInput();
    }

    function focusInput() {
        authWidget?.focusInput();
    }

    function showPowerMenu() {
        powerMenu.show();
    }

    function contentColor(mode, custom) {
        switch (mode) {
        case "primary":
            return Theme.primary;
        case "secondary":
            return Theme.secondary;
        case "custom":
            return custom;
        }
        return Theme.lockScreenContentColor;
    }

    function cycleKeyboardLayout() {
        if (CompositorService.isNiri) {
            NiriService.cycleKeyboardLayout();
            return;
        }
        if (!CompositorService.isHyprland)
            return;
        Quickshell.execDetached(["hyprctl", "switchxkblayout", hyprlandKeyboard, "next"]);
        updateHyprlandLayout();
    }

    function desktopIdFromPath(path) {
        if (!path)
            return "";
        const parts = path.split("/");
        const id = parts.length > 0 ? parts[parts.length - 1] : path;
        return id || "";
    }

    readonly property string xdgDataDirs: Quickshell.env("XDG_DATA_DIRS")
    property var screen: null
    readonly property int maxTextureSize: 8192
    readonly property real screenScale: screen?.devicePixelRatio || 1
    readonly property int textureWidth: Math.min(Math.round((screen?.width ?? width) * screenScale), maxTextureSize)
    readonly property int textureHeight: Math.min(Math.round((screen?.height ?? height) * screenScale), maxTextureSize)
    property string hyprlandCurrentLayout: ""
    property string hyprlandKeyboard: ""
    property int hyprlandLayoutCount: 0
    readonly property int keyboardLayoutCount: {
        if (CompositorService.isNiri)
            return NiriService.keyboardLayoutNames.length;
        if (CompositorService.isHyprland)
            return hyprlandLayoutCount;
        return 0;
    }
    readonly property string keyboardLayoutLabel: {
        if (CompositorService.isNiri)
            return LayoutCodes.layoutCode(NiriService.getCurrentKeyboardLayoutName());
        if (CompositorService.isHyprland)
            return hyprlandCurrentLayout;
        return "";
    }
    readonly property string pamState: GreeterState.pamState
    property bool isPrimaryScreen: !Quickshell.screens?.length || screen?.name === Quickshell.screens[0]?.name

    property bool weatherInitialized: false
    property int memoryFlushDelayMs: 120
    property string pendingLaunchCommand: ""
    property string pendingLaunchSessionId: ""
    property var pendingLaunchEnv: []
    property int passwordFailureCount: 0
    property int passwordAttemptLimitHint: 0
    property string greetdPamText: ""
    property string systemAuthPamText: ""
    property string commonAuthPamText: ""
    property string passwordAuthPamText: ""
    property string systemLoginPamText: ""
    property string systemLocalLoginPamText: ""
    property string commonAuthPcPamText: ""
    property string loginPamText: ""
    property string faillockConfigText: ""
    property string externalAuthAutoStartedForUser: ""
    property bool fprintdProbeComplete: false
    property bool fprintdHasDevice: false
    property int fprintFailureCount: 0
    property bool fprintFeedbackVisible: false
    property bool autoLoginOnSuccess: false
    readonly property bool greeterPamStackHasFprint: greeterPamStackHasModule("pam_fprintd")
    // Falls back to PAM-only detection until the fprintd D-Bus probe completes.
    readonly property bool greeterPamHasFprint: greeterPamStackHasFprint && (!fprintdProbeComplete || fprintdHasDevice)
    readonly property int greeterFprintMaxTries: Math.max(1, parsePamModuleOption(greeterPamModuleLine("pam_fprintd.so"), "max-tries", 3))
    readonly property bool greeterPamHasU2f: greeterPamStackHasModule("pam_u2f")
    readonly property bool greeterPamHasFaceAuth: greeterPamStackHasModule("pam_howdy") || greeterPamStackHasModule("pam_sentinel") || greeterPamStackHasModule("pam_face") || greeterPamStackHasModule("pam_gaze") || greeterPamStackHasModule("libbiopass_pam")
    readonly property bool greeterPamHasHowdy: greeterPamHasFaceAuth
    readonly property bool greeterExternalAuthAvailable: (greeterPamHasFprint && SettingsData.greeterEnableFprint) || (greeterPamHasU2f && SettingsData.greeterEnableU2f) || greeterPamHasFaceAuth
    readonly property bool greeterPamHasExternalAuth: greeterPamHasFprint || greeterPamHasU2f || greeterPamHasFaceAuth
    readonly property bool externalAuthInProgress: GreeterState.awaitingExternalAuth || (Greetd.state !== GreetdState.Inactive && GreeterState.passwordSubmitRequested && greeterPamHasExternalAuth && !GreeterState.pendingPasswordResponse)
    readonly property string externalAuthStatusMessage: {
        if (!externalAuthInProgress)
            return "";
        if (greeterPamHasFprint && greeterPamHasU2f)
            return I18n.tr("Awaiting fingerprint or security key authentication");
        if (greeterPamHasFprint)
            return I18n.tr("Awaiting fingerprint authentication");
        if (greeterPamHasFaceAuth)
            return I18n.tr("Awaiting face authentication");
        return I18n.tr("Awaiting security key authentication");
    }
    readonly property string fprintAttemptMessage: {
        if (!fprintFeedbackVisible || fprintFailureCount <= 0 || !greeterPamHasFprint)
            return "";
        if (fprintFailureCount >= greeterFprintMaxTries)
            return I18n.tr("Maximum fingerprint attempts reached. Please use password.");
        return I18n.tr("Fingerprint not recognized (%1/%2). Please try again or use password.", "lock screen message, %1 is attempts used, %2 is max attempts").arg(fprintFailureCount).arg(greeterFprintMaxTries);
    }
    readonly property string authDisplayMessage: GreeterState.authFeedbackMessage || fprintAttemptMessage || externalAuthStatusMessage
    readonly property bool authDisplayMessageIsError: GreeterState.authFeedbackMessage !== "" || fprintAttemptMessage !== ""
    readonly property bool autoLoginAvailable: GreetdSettings.rememberLastUser && GreetdSettings.rememberLastSession
    readonly property bool multipleUsersAvailable: GreeterUsersService.loaded && GreeterUsersService.users.length > 1
    // Single-user systems get the picker too when auto-login is available, so the
    // auto-login toggle lives inside the dropdown instead of floating on its own.
    readonly property bool pickerAvailable: multipleUsersAvailable || (GreeterUsersService.loaded && GreeterUsersService.users.length === 1 && autoLoginAvailable)
    readonly property bool showUserPicker: pickerAvailable && !GreeterState.showPasswordInput && !manualUsernameEntry
    readonly property bool showAccountSwitchLink: pickerAvailable && manualUsernameEntry && !GreeterState.showPasswordInput && !GreeterState.unlocking
    readonly property int userPickerMaxHeight: Math.min(400, Math.max(120, height * 0.35))
    property bool userListOpen: false
    property bool manualUsernameEntry: false
    property bool skipAutoSelectUser: false
    property string pickerThemeUsername: ""
    readonly property bool startupSettled: SettingsData.loaded && SessionData.loaded && !Theme.loading && GreeterUsersService.ready && GreetdMemory.memoryReady
    property bool revealed: false
    property int revealTimeoutMs: 3000

    onStartupSettledChanged: Qt.callLater(revealWhenSettled)

    // Handlers that react to the same load may still switch the config dir, so the check runs after them.
    function revealWhenSettled() {
        if (!startupSettled)
            return;
        revealed = true;
    }

    function initWeatherService() {
        if (weatherInitialized)
            return;
        if (!GreetdSettings.settingsLoaded)
            return;
        const status = SettingsData.greeterWidgetInstances.find(instance => instance.widgetType === "lockStatus");
        if (!status || status.enabled === false || status.config?.showWeather === false)
            return;
        weatherInitialized = true;
        WeatherService.addRef();
        WeatherService.forceRefresh();
    }

    function stripPamComment(line) {
        if (!line)
            return "";
        const trimmed = line.trim();
        if (!trimmed || trimmed.startsWith("#"))
            return "";
        const hashIdx = trimmed.indexOf("#");
        if (hashIdx >= 0)
            return trimmed.substring(0, hashIdx).trim();
        return trimmed;
    }

    function pamModuleLine(pamText, moduleName) {
        if (!pamText || !moduleName)
            return "";
        const lines = pamText.split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const line = stripPamComment(lines[i]);
            if (!line)
                continue;
            if (line.includes(moduleName))
                return line;
        }
        return "";
    }

    function pamTextIncludesFile(pamText, filename) {
        if (!pamText || !filename)
            return false;
        const lines = pamText.split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const line = stripPamComment(lines[i]);
            if (!line)
                continue;
            if (line.includes(filename) && (line.includes("include") || line.includes("substack") || line.startsWith("@include")))
                return true;
        }
        return false;
    }

    function greeterPamModuleLine(moduleName) {
        const directLine = pamModuleLine(greetdPamText, moduleName);
        if (directLine)
            return directLine;
        const includedPamStacks = [["system-auth", systemAuthPamText], ["common-auth", commonAuthPamText], ["password-auth", passwordAuthPamText], ["system-login", systemLoginPamText], ["system-local-login", systemLocalLoginPamText], ["common-auth-pc", commonAuthPcPamText], ["login", loginPamText]];
        for (let i = 0; i < includedPamStacks.length; i++) {
            const stack = includedPamStacks[i];
            if (!pamTextIncludesFile(greetdPamText, stack[0]))
                continue;
            const includedLine = pamModuleLine(stack[1], moduleName);
            if (includedLine)
                return includedLine;
        }
        return "";
    }

    function greeterPamStackHasModule(moduleName) {
        return greeterPamModuleLine(moduleName) !== "";
    }

    function parsePamModuleOption(line, option, fallback) {
        if (!line)
            return fallback;
        const match = line.match(new RegExp("\\b" + option + "\\s*=\\s*(-?\\d+)\\b", "i"));
        if (!match)
            return fallback;
        const parsed = parseInt(match[1], 10);
        return isNaN(parsed) ? fallback : parsed;
    }

    function usesPamLockoutPolicy(pamText) {
        if (!pamText)
            return false;
        const lines = pamText.split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const line = stripPamComment(lines[i]);
            if (!line)
                continue;
            if (line.includes("pam_faillock.so") || line.includes("pam_tally2.so") || line.includes("pam_tally.so"))
                return true;
        }
        return false;
    }

    function parsePamLineDenyValue(pamText) {
        if (!pamText)
            return -1;
        const lines = pamText.split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const line = stripPamComment(lines[i]);
            if (!line)
                continue;
            if (!line.includes("pam_faillock.so") && !line.includes("pam_tally2.so") && !line.includes("pam_tally.so"))
                continue;
            const denyMatch = line.match(/\bdeny\s*=\s*(\d+)\b/i);
            if (!denyMatch)
                continue;
            const parsed = parseInt(denyMatch[1], 10);
            if (!isNaN(parsed))
                return parsed;
        }
        return -1;
    }

    function parseFaillockDenyValue(configText) {
        if (!configText)
            return -1;
        const lines = configText.split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const line = stripPamComment(lines[i]);
            if (!line)
                continue;
            const denyMatch = line.match(/^deny\s*=\s*(\d+)\s*$/i);
            if (!denyMatch)
                continue;
            const parsed = parseInt(denyMatch[1], 10);
            if (!isNaN(parsed))
                return parsed;
        }
        return -1;
    }

    function refreshPasswordAttemptPolicyHint() {
        const pamSources = [greetdPamText, systemAuthPamText, commonAuthPamText, passwordAuthPamText, systemLoginPamText, systemLocalLoginPamText, commonAuthPcPamText, loginPamText];
        let lockoutConfigured = false;
        let denyFromPam = -1;
        for (let i = 0; i < pamSources.length; i++) {
            const source = pamSources[i];
            if (!source)
                continue;
            if (usesPamLockoutPolicy(source))
                lockoutConfigured = true;
            const denyValue = parsePamLineDenyValue(source);
            if (denyValue >= 0 && (denyFromPam < 0 || denyValue < denyFromPam))
                denyFromPam = denyValue;
        }

        if (!lockoutConfigured) {
            passwordAttemptLimitHint = 0;
            return;
        }

        const denyFromConfig = parseFaillockDenyValue(faillockConfigText);
        if (denyFromConfig >= 0) {
            passwordAttemptLimitHint = denyFromConfig;
            return;
        }

        if (denyFromPam >= 0) {
            passwordAttemptLimitHint = denyFromPam;
            return;
        }

        // pam_faillock default deny value when no explicit config is set.
        passwordAttemptLimitHint = 3;
    }

    function isLikelyLockoutMessage(message) {
        const lower = (message || "").toLowerCase();
        return lower.includes("account is locked") || lower.includes("too many") || lower.includes("maximum number of");
    }

    function currentAuthMessage() {
        if (GreeterState.pamState === "error")
            return I18n.tr("Authentication error - try again");
        if (GreeterState.pamState === "max")
            return I18n.tr("Too many failed attempts - account may be locked");
        if (GreeterState.pamState === "fail") {
            if (passwordAttemptLimitHint > 0) {
                const attempt = Math.max(1, Math.min(passwordFailureCount, passwordAttemptLimitHint));
                const remaining = Math.max(passwordAttemptLimitHint - attempt, 0);
                if (remaining > 0) {
                    return I18n.tr("Authentication failed - attempt %1 of %2").arg(attempt).arg(passwordAttemptLimitHint);
                }
                return I18n.tr("Authentication failed - lockout can occur");
            }
            return I18n.tr("Authentication failed - try again");
        }
        return "";
    }

    function clearAuthFeedback() {
        GreeterState.pamState = "";
        GreeterState.authFeedbackMessage = "";
    }

    Connections {
        target: GreetdSettings
        function onSettingsLoadedChanged() {
            if (GreetdSettings.settingsLoaded) {
                initWeatherService();
                if (isPrimaryScreen) {
                    applyLastSuccessfulUser();
                    finalizeSessionSelection();
                }
            }
        }

        function onRememberLastUserChanged() {
            if (!isPrimaryScreen)
                return;
            if (!GreetdSettings.rememberLastUser && GreetdMemory.lastSuccessfulUser) {
                GreetdMemory.setLastSuccessfulUser("");
            }
            applyLastSuccessfulUser();
        }

        function onRememberLastSessionChanged() {
            if (!isPrimaryScreen)
                return;
            if (!GreetdSettings.rememberLastSession && (GreetdMemory.lastSessionId || GreetdMemory.lastSessionDesktopId)) {
                GreetdMemory.setLastSession("", "");
            }
            finalizeSessionSelection();
        }
    }

    component PamServiceFile: FileView {
        id: pamFile
        required property string service
        property bool vendor: false
        signal missing

        path: (vendor ? "/usr/lib/pam.d/" : "/etc/pam.d/") + service
        printErrors: false
        onLoadFailed: error => {
            if (!vendor && error === FileViewError.FileNotFound) {
                Qt.callLater(() => pamFile.vendor = true);
                return;
            }
            missing();
        }
    }

    PamServiceFile {
        id: greetdPamWatcher
        service: "greetd"
        onLoaded: {
            root.greetdPamText = text();
            root.refreshPasswordAttemptPolicyHint();
            root.maybeAutoStartExternalAuth();
        }
        onMissing: {
            root.greetdPamText = "";
            root.refreshPasswordAttemptPolicyHint();
        }
    }

    PamServiceFile {
        id: systemAuthPamWatcher
        service: "system-auth"
        onLoaded: {
            root.systemAuthPamText = text();
            root.refreshPasswordAttemptPolicyHint();
            root.maybeAutoStartExternalAuth();
        }
        onMissing: {
            root.systemAuthPamText = "";
            root.refreshPasswordAttemptPolicyHint();
        }
    }

    PamServiceFile {
        id: commonAuthPamWatcher
        service: "common-auth"
        onLoaded: {
            root.commonAuthPamText = text();
            root.refreshPasswordAttemptPolicyHint();
            root.maybeAutoStartExternalAuth();
        }
        onMissing: {
            root.commonAuthPamText = "";
            root.refreshPasswordAttemptPolicyHint();
        }
    }

    PamServiceFile {
        id: passwordAuthPamWatcher
        service: "password-auth"
        onLoaded: {
            root.passwordAuthPamText = text();
            root.refreshPasswordAttemptPolicyHint();
            root.maybeAutoStartExternalAuth();
        }
        onMissing: {
            root.passwordAuthPamText = "";
            root.refreshPasswordAttemptPolicyHint();
        }
    }

    PamServiceFile {
        id: systemLoginPamWatcher
        service: "system-login"
        onLoaded: {
            root.systemLoginPamText = text();
            root.refreshPasswordAttemptPolicyHint();
            root.maybeAutoStartExternalAuth();
        }
        onMissing: {
            root.systemLoginPamText = "";
            root.refreshPasswordAttemptPolicyHint();
        }
    }

    PamServiceFile {
        id: systemLocalLoginPamWatcher
        service: "system-local-login"
        onLoaded: {
            root.systemLocalLoginPamText = text();
            root.refreshPasswordAttemptPolicyHint();
            root.maybeAutoStartExternalAuth();
        }
        onMissing: {
            root.systemLocalLoginPamText = "";
            root.refreshPasswordAttemptPolicyHint();
        }
    }

    PamServiceFile {
        id: commonAuthPcPamWatcher
        service: "common-auth-pc"
        onLoaded: {
            root.commonAuthPcPamText = text();
            root.refreshPasswordAttemptPolicyHint();
            root.maybeAutoStartExternalAuth();
        }
        onMissing: {
            root.commonAuthPcPamText = "";
            root.refreshPasswordAttemptPolicyHint();
        }
    }

    PamServiceFile {
        id: loginPamWatcher
        service: "login"
        onLoaded: {
            root.loginPamText = text();
            root.refreshPasswordAttemptPolicyHint();
            root.maybeAutoStartExternalAuth();
        }
        onMissing: {
            root.loginPamText = "";
            root.refreshPasswordAttemptPolicyHint();
        }
    }

    FileView {
        id: faillockConfigWatcher
        path: "/etc/security/faillock.conf"
        printErrors: false
        onLoaded: {
            root.faillockConfigText = text();
            root.refreshPasswordAttemptPolicyHint();
        }
        onLoadFailed: {
            root.faillockConfigText = "";
            root.refreshPasswordAttemptPolicyHint();
        }
    }

    Component.onCompleted: {
        revealWhenSettled();
        initWeatherService();
        refreshPasswordAttemptPolicyHint();

        if (isPrimaryScreen)
            applyLastSuccessfulUser();

        if (CompositorService.isHyprland)
            updateHyprlandLayout();

        fprintdDeviceProbe.running = true;
    }

    function applyPickerPreviewTheme() {
        let previewUser = (pickerThemeUsername || "").trim();
        if (!previewUser && GreetdSettings.rememberLastUser)
            previewUser = (GreetdMemory.lastSuccessfulUser || "").trim();
        if (previewUser)
            GreeterUserTheme.applyForUser(previewUser);
        else
            GreeterUserTheme.applyDefault();
    }

    function applyLastSuccessfulUser() {
        if (root.skipAutoSelectUser)
            return;
        if (!GreetdSettings.settingsLoaded || !GreetdSettings.rememberLastUser)
            return;
        const lastUser = GreetdMemory.lastSuccessfulUser;
        if (lastUser && !GreeterState.showPasswordInput && !GreeterState.username) {
            selectUser(lastUser);
        }
    }

    function enterManualUsernameEntry() {
        if (!root.pickerAvailable || GreeterState.showPasswordInput)
            return;
        root.manualUsernameEntry = true;
        root.userListOpen = false;
        GreeterState.username = "";
        GreeterState.usernameInput = "";
        root.clearInput();
        root.applyPickerPreviewTheme();
        Qt.callLater(root.focusInput);
    }

    function returnToUserListFromManualEntry() {
        if (!root.pickerAvailable)
            return;
        root.manualUsernameEntry = false;
        root.userListOpen = true;
        GreeterState.username = "";
        GreeterState.usernameInput = "";
        root.clearInput();
        root.applyPickerPreviewTheme();
    }

    function returnToUserPicker() {
        if (!root.pickerAvailable || GreeterState.unlocking)
            return;
        root.manualUsernameEntry = false;
        root.skipAutoSelectUser = true;
        GreeterState.sessionManuallySelected = false;
        clearAuthFeedback();
        passwordFailureCount = 0;
        resetFingerprintFeedback();
        stopFprintStatusMonitor();
        externalAuthAutoStartedForUser = "";
        if (Greetd.state !== GreetdState.Inactive)
            Greetd.cancelSession();
        const previousUser = GreeterState.username;
        GreeterState.reset();
        root.clearInput();
        if (previousUser)
            root.pickerThemeUsername = previousUser;
        root.applyPickerPreviewTheme();
        root.userListOpen = true;
    }

    function selectUser(rawValue) {
        const user = (rawValue || "").trim();
        if (!user)
            return;
        root.manualUsernameEntry = false;
        root.skipAutoSelectUser = false;
        submitUsername(user);
    }

    function submitUsername(rawValue) {
        const user = (rawValue || "").trim();
        if (!user)
            return;
        const userChanged = GreeterState.username !== user;
        if (userChanged) {
            passwordFailureCount = 0;
            clearAuthFeedback();
            resetFingerprintFeedback();
            stopFprintStatusMonitor();
            externalAuthAutoStartedForUser = "";
        }
        root.pickerThemeUsername = user;
        GreeterState.username = user;
        if (userChanged)
            finalizeSessionSelection();
        GreeterState.usernameInput = user;
        GreeterState.showPasswordInput = true;
        root.userListOpen = false;
        GreeterState.passwordBuffer = "";
        GreeterState.pendingPasswordResponse = false;
        GreeterState.passwordSubmitRequested = false;
        maybeAutoStartExternalAuth();
    }

    function submitBufferedPassword() {
        GreeterState.pendingPasswordResponse = false;
        GreeterState.passwordSubmitRequested = false;
        GreeterState.awaitingExternalAuth = false;
        // Some PAM stacks expect an explicit empty response to advance U2F/fprint or fail normally.
        Greetd.respond(GreeterState.passwordBuffer || "");
        GreeterState.passwordBuffer = "";
        root.clearInput();
        return true;
    }

    function startAuthSession(submitPassword) {
        submitPassword = submitPassword === true;
        if (!GreeterState.showPasswordInput || !GreeterState.username)
            return;
        if (GreeterState.unlocking)
            return;
        const hasPasswordBuffer = GreeterState.passwordBuffer && GreeterState.passwordBuffer.length > 0;
        if (Greetd.state !== GreetdState.Inactive) {
            if (!submitPassword && !hasPasswordBuffer && GreeterState.pendingPasswordResponse && root.greeterExternalAuthAvailable)
                Greetd.cancelSession();
            else if (GreeterState.pendingPasswordResponse && submitPassword)
                submitBufferedPassword();
            else if (submitPassword)
                GreeterState.passwordSubmitRequested = true;
            if (Greetd.state !== GreetdState.Inactive)
                return;
        }
        if (!submitPassword && !hasPasswordBuffer && !root.greeterExternalAuthAvailable)
            return;
        GreeterState.pendingPasswordResponse = false;
        GreeterState.passwordSubmitRequested = submitPassword;
        GreeterState.awaitingExternalAuth = !submitPassword && !hasPasswordBuffer && root.greeterExternalAuthAvailable;
        if (GreeterState.awaitingExternalAuth) {
            root.resetFingerprintFeedback();
            root.startFprintStatusMonitor();
        }
        Greetd.createSession(GreeterState.username);
    }

    function maybeAutoStartExternalAuth() {
        if (!GreeterState.showPasswordInput || !GreeterState.username)
            return;
        if (!root.greeterExternalAuthAvailable)
            return;
        if (GreeterState.unlocking || Greetd.state !== GreetdState.Inactive)
            return;
        if (GreeterState.passwordSubmitRequested)
            return;
        if (GreeterState.passwordBuffer && GreeterState.passwordBuffer.length > 0)
            return;
        if (externalAuthAutoStartedForUser === GreeterState.username)
            return;

        externalAuthAutoStartedForUser = GreeterState.username;
        startAuthSession(false);
    }

    function resetFingerprintFeedback() {
        root.fprintFailureCount = 0;
        root.fprintFeedbackVisible = false;
        fprintFeedbackResetTimer.stop();
    }

    function startFprintStatusMonitor() {
        if (!root.greeterPamHasFprint || !SettingsData.greeterEnableFprint)
            return;
        fprintMonitorStopTimer.stop();
        if (fprintStatusMonitor.running)
            return;
        fprintStatusMonitor.running = true;
    }

    function stopFprintStatusMonitor() {
        fprintMonitorStopTimer.stop();
        if (fprintStatusMonitor.running)
            fprintStatusMonitor.running = false;
    }

    function handleFprintStatusLine(line) {
        const match = line.match(/VerifyStatus\s*\(\s*['"]([^'"]+)['"]\s*,\s*(true|false)\s*\)/);
        if (!match || match[2] !== "true" || match[1] !== "verify-no-match")
            return;
        if (root.fprintFailureCount >= root.greeterFprintMaxTries)
            return;
        root.fprintFailureCount = root.fprintFailureCount + 1;
        root.fprintFeedbackVisible = true;
        if (root.fprintFailureCount >= root.greeterFprintMaxTries) {
            fprintFeedbackResetTimer.stop();
            return;
        }
        fprintFeedbackResetTimer.restart();
    }

    Component.onDestruction: {
        if (weatherInitialized)
            WeatherService.removeRef();
    }

    function updateHyprlandLayout() {
        if (CompositorService.isHyprland) {
            hyprlandLayoutProcess.running = true;
        }
    }

    Process {
        id: greeterAutoLoginPendingProcess
        command: ["sh", "-c", "mkdir -p $(dirname " + JSON.stringify((Quickshell.env("DMS_GREET_CFG_DIR") || "/var/cache/dms-greeter") + "/.local/state/auto-login-sync-pending") + ") && touch " + JSON.stringify((Quickshell.env("DMS_GREET_CFG_DIR") || "/var/cache/dms-greeter") + "/.local/state/auto-login-sync-pending")]
        running: false
    }

    Process {
        id: hyprlandLayoutProcess
        running: false
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    const mainKeyboard = data.keyboards.find(kb => kb.main === true);
                    if (!mainKeyboard) {
                        hyprlandCurrentLayout = "";
                        hyprlandLayoutCount = 0;
                        return;
                    }
                    hyprlandKeyboard = mainKeyboard.name;
                    if (mainKeyboard.active_keymap) {
                        hyprlandCurrentLayout = LayoutCodes.layoutCode(mainKeyboard.active_keymap);
                    } else {
                        hyprlandCurrentLayout = "";
                    }
                    hyprlandLayoutCount = mainKeyboard.layout ? mainKeyboard.layout.split(",").length : 0;
                } catch (e) {
                    hyprlandCurrentLayout = "";
                    hyprlandLayoutCount = 0;
                }
            }
        }
    }

    // Probe fprintd D-Bus for physically enrolled scanners to eliminate PAM stack false-positives.
    Process {
        id: fprintdDeviceProbe
        running: false
        // sh wrapper: emits PROBE_UNAVAILABLE if gdbus is absent or fprintd unreachable,
        // keeping the PAM-only fallback active in those cases.
        command: ["sh", "-c", "command -v gdbus >/dev/null 2>&1 || { echo PROBE_UNAVAILABLE; exit 0; }; " + "gdbus call --system " + "--dest net.reactivated.Fprint " + "--object-path /net/reactivated/Fprint/Manager " + "--method net.reactivated.Fprint.Manager.GetDevices 2>/dev/null " + "|| echo PROBE_UNAVAILABLE"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (text.includes("PROBE_UNAVAILABLE"))
                    return; // PAM-only fallback stays active
                root.fprintdHasDevice = text.includes("objectpath");
                root.fprintdProbeComplete = true;
                root.maybeAutoStartExternalAuth();
            }
        }
        onExited: function (exitCode, exitStatus) {
            if (!root.fprintdProbeComplete)
                root.maybeAutoStartExternalAuth(); // PAM-only fallback stays active
        }
    }

    Process {
        id: fprintStatusMonitor
        running: false
        command: ["gdbus", "monitor", "--system", "--dest", "net.reactivated.Fprint"]
        stdout: SplitParser {
            onRead: line => root.handleFprintStatusLine(line)
        }
    }

    Connections {
        target: CompositorService.isHyprland ? Hyprland : null
        enabled: CompositorService.isHyprland

        function onRawEvent(event) {
            if (event.name === "activelayout")
                updateHyprlandLayout();
        }
    }

    Connections {
        target: GreetdMemory
        enabled: isPrimaryScreen
        function onLastSuccessfulUserChanged() {
            applyLastSuccessfulUser();
        }
        function onMemoryReadyChanged() {
            finalizeSessionSelection();
        }
    }

    Connections {
        target: GreeterUsersService
        function onLoadedChanged() {
            if (GreeterUsersService.loaded && isPrimaryScreen)
                applyPickerPreviewTheme();
        }
        function onSyncedThemePathsChanged() {
            if (!isPrimaryScreen)
                return;
            if (GreeterState.username)
                GreeterUserTheme.applyForUser(GreeterState.username);
            else if (root.showUserPicker || root.userListOpen)
                applyPickerPreviewTheme();
        }
    }

    Connections {
        target: GreeterState
        function onUsernameChanged() {
            if (GreeterState.username) {
                root.pickerThemeUsername = GreeterState.username;
                GreeterUserTheme.applyForUser(GreeterState.username);
            } else if (root.showUserPicker || root.userListOpen) {
                applyPickerPreviewTheme();
            }
        }
        function onShowPasswordInputChanged() {
            if (GreeterState.showPasswordInput)
                root.userListOpen = false;
        }
    }

    onShowUserPickerChanged: {
        if (showUserPicker && !GreeterState.username)
            applyPickerPreviewTheme();
        if (!showUserPicker)
            userListOpen = false;
    }

    Rectangle {
        anchors.fill: parent
        color: SettingsData.effectiveWallpaperBackgroundColor
    }

    readonly property bool hasCustomWallpaper: SettingsData.lockScreenWallpaperPath !== ""
    readonly property string wallpaperSource: {
        if (hasCustomWallpaper)
            return encodeFileUrl(GreetdSettings.resolveUserPath(SettingsData.lockScreenWallpaperPath));
        var w = SessionData.getMonitorWallpaperImage(screen?.name ?? "");
        return (w && !w.startsWith("#")) ? encodeFileUrl(w) : "";
    }
    readonly property string wallpaperFillModeName: {
        if (SettingsData.lockScreenWallpaperFillMode !== "")
            return SettingsData.lockScreenWallpaperFillMode;
        return hasCustomWallpaper ? "Fill" : SessionData.getMonitorWallpaperFillMode(screen?.name ?? "");
    }

    DankBackdrop {
        anchors.fill: parent
        screenName: root.screen?.name ?? ""
        blur: Theme.lockScreenBlur
        blurMax: Theme.lockScreenBlurMax
        visible: root.wallpaperSource === "" || wallpaperBackground.status === Image.Error
    }

    Image {
        id: wallpaperBackground

        anchors.fill: parent
        source: root.wallpaperSource
        sourceSize: Qt.size(root.textureWidth, root.textureHeight)
        fillMode: Theme.getFillMode(root.wallpaperFillModeName)
        smooth: true
        asynchronous: false
        cache: true
        visible: source !== ""
        layer.enabled: true

        layer.effect: MultiEffect {
            autoPaddingEnabled: false
            blurEnabled: true
            blur: Theme.lockScreenBlur
            blurMax: Theme.lockScreenBlurMax
            blurMultiplier: 1
        }

        Behavior on opacity {
            NumberAnimation {
                duration: LockMetrics.effectsDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.expressiveCurves.expressiveEffects
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.screenOffColor
        opacity: Theme.lockScreenScrimAlpha
    }

    MouseArea {
        anchors.fill: parent
        enabled: root.userListOpen
        visible: root.userListOpen
        onClicked: root.userListOpen = false
    }

    GreeterWidgetLayer {
        anchors.fill: parent
        focus: true
        screenName: root.screen?.name ?? ""
        lockHost: root
    }

    property string currentSessionName: GreeterState.sessionList[GreeterState.currentSessionIndex] || ""

    function finalizeSessionSelection() {
        if (GreeterState.sessionManuallySelected)
            return;
        if (GreeterState.sessionList.length === 0)
            return;
        if (!GreetdMemory.memoryReady)
            return;
        if (!GreetdSettings.settingsLoaded)
            return;

        const saved = rememberedSession();
        const savedSession = saved?.sessionId || "";
        const savedDesktopId = saved ? (saved.desktopId || desktopIdFromPath(saved.sessionId)) : "";
        for (var i = 0; i < GreeterState.sessionPaths.length; i++) {
            if ((savedDesktopId && GreeterState.sessionDesktopIds[i] === savedDesktopId) || (savedSession && GreeterState.sessionPaths[i] === savedSession)) {
                selectSessionIndex(i);
                return;
            }
        }
        selectSessionIndex(0);
    }

    function rememberedSession() {
        if (!GreetdSettings.rememberLastSession)
            return null;
        const forUser = GreetdMemory.sessionForUser(GreeterState.username);
        if (forUser)
            return forUser;
        if (!GreetdMemory.lastSessionId && !GreetdMemory.lastSessionDesktopId)
            return null;
        return {
            sessionId: GreetdMemory.lastSessionId,
            desktopId: GreetdMemory.lastSessionDesktopId
        };
    }

    function selectSessionIndex(index) {
        GreeterState.currentSessionIndex = index;
        GreeterState.selectedSession = GreeterState.sessionExecs[index] || "";
        GreeterState.selectedSessionPath = GreeterState.sessionPaths[index] || "";
        GreeterState.selectedSessionDesktopId = GreeterState.sessionDesktopIds[index] || "";
        GreeterState.selectedSessionDesktopNames = GreeterState.sessionDesktopNames[index] || "";
    }

    // Highest XDG precedence first, so a Hidden=true file in an earlier dir shadows a later one.
    property var sessionDirs: {
        const homeDir = Quickshell.env("HOME") || "";
        const dataDirs = [];

        if (homeDir)
            dataDirs.push(homeDir + "/.local/share");

        if (xdgDataDirs) {
            xdgDataDirs.split(":").forEach(dir => {
                if (dir)
                    dataDirs.push(dir);
            });
        }

        dataDirs.push("/usr/local/share", "/usr/share");

        const dirs = [];
        dataDirs.forEach(dir => {
            [dir + "/wayland-sessions", dir + "/xsessions"].forEach(sub => {
                if (!dirs.includes(sub))
                    dirs.push(sub);
            });
        });
        return dirs;
    }

    property var _pendingFiles: ({})
    property int _pendingCount: 0

    // Keyed by desktop id. Files load asynchronously, so directory priority decides precedence, not load order.
    property var _sessionEntries: ({})

    function _addSession(path, priority, name, exec, desktopNames, hidden) {
        const desktopId = desktopIdFromPath(path);
        const existing = _sessionEntries[desktopId];
        if (existing && existing.priority <= priority)
            return;
        _sessionEntries[desktopId] = {
            "priority": priority,
            "path": path,
            "name": name,
            "exec": exec,
            "desktopNames": desktopNames,
            "hidden": hidden
        };
        _rebuildSessionList();
    }

    function _rebuildSessionList() {
        const names = [];
        const execs = [];
        const paths = [];
        const desktopIds = [];
        const desktopNamesList = [];
        for (const desktopId in _sessionEntries) {
            const entry = _sessionEntries[desktopId];
            if (entry.hidden || !entry.name || !entry.exec || names.includes(entry.name))
                continue;
            names.push(entry.name);
            execs.push(entry.exec);
            paths.push(entry.path);
            desktopIds.push(desktopId);
            desktopNamesList.push(entry.desktopNames);
        }
        GreeterState.sessionList = names;
        GreeterState.sessionExecs = execs;
        GreeterState.sessionPaths = paths;
        GreeterState.sessionDesktopIds = desktopIds;
        GreeterState.sessionDesktopNames = desktopNamesList;

        const selectedIdx = desktopIds.indexOf(GreeterState.selectedSessionDesktopId);
        if (selectedIdx >= 0)
            GreeterState.currentSessionIndex = selectedIdx;
    }

    function _parseDesktopFile(content, path, priority) {
        let name = "";
        let exec = "";
        let desktopNames = "";
        let hidden = false;
        let inDesktopEntry = false;
        const lines = content.split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (line.startsWith("[")) {
                inDesktopEntry = line === "[Desktop Entry]";
                continue;
            }
            if (!inDesktopEntry)
                continue;
            if (!name && line.startsWith("Name="))
                name = line.substring(5).trim();
            else if (!exec && line.startsWith("Exec="))
                exec = line.substring(5).trim();
            else if (!desktopNames && line.startsWith("DesktopNames="))
                desktopNames = line.substring(13).trim();
            else if (line === "Hidden=true" || line === "NoDisplay=true")
                hidden = true;
        }
        _addSession(path, priority, name, exec, desktopNames, hidden);
    }

    function sessionLaunchEnv(sessionDesktopId, desktopNames) {
        const env = ["XDG_SESSION_TYPE=wayland"];
        const desktopSession = (sessionDesktopId || "").replace(/\.desktop$/, "");
        if (desktopSession)
            env.push("XDG_SESSION_DESKTOP=" + desktopSession, "DESKTOP_SESSION=" + desktopSession);
        const currentDesktop = (desktopNames || "").replace(/;/g, ":").replace(/^:+|:+$/g, "");
        if (currentDesktop)
            env.push("XDG_CURRENT_DESKTOP=" + currentDesktop);
        return env;
    }

    function _loadDesktopFile(filePath, priority) {
        if (_pendingFiles[filePath])
            return;
        _pendingFiles[filePath] = true;
        _pendingCount++;

        const loader = desktopFileLoader.createObject(root, {
            "filePath": filePath,
            "priority": priority
        });
    }

    function _onFileLoaded(filePath) {
        _pendingCount--;
        if (_pendingCount === 0)
            Qt.callLater(finalizeSessionSelection);
    }

    Component {
        id: desktopFileLoader

        FileView {
            id: fv
            property string filePath: ""
            property int priority: 0
            path: filePath

            onLoaded: {
                root._parseDesktopFile(text(), filePath, priority);
                root._onFileLoaded(filePath);
                fv.destroy();
            }

            onLoadFailed: {
                root._onFileLoaded(filePath);
                fv.destroy();
            }
        }
    }

    Repeater {
        model: isPrimaryScreen ? sessionDirs : []

        Item {
            id: sessionDir
            required property string modelData
            required property int index

            // Bare index here resolves to FolderListModel.index(), not the delegate property.
            FolderListModel {
                folder: encodeFileUrl(sessionDir.modelData)
                nameFilters: ["*.desktop"]
                showDirs: false
                showDotAndDotDot: false

                onStatusChanged: {
                    if (status !== FolderListModel.Ready)
                        return;
                    for (let i = 0; i < count; i++) {
                        let fp = get(i, "filePath");
                        if (fp.startsWith("file://"))
                            fp = fp.substring(7);
                        root._loadDesktopFile(fp, sessionDir.index);
                    }
                }
            }
        }
    }

    Connections {
        target: Greetd
        enabled: isPrimaryScreen

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            // greetd answers a cancelled session's pending request after cancelSession() already went Inactive.
            if (Greetd.state === GreetdState.Inactive)
                return;
            GreeterState.authPromptText = responseRequired ? (message || "").replace(/:\s*$/, "").trim() : "";
            if (responseRequired) {
                GreeterState.awaitingExternalAuth = false;
                GreeterState.pendingPasswordResponse = true;
                fprintMonitorStopTimer.restart();
                if (root.fprintFailureCount < root.greeterFprintMaxTries) {
                    root.fprintFeedbackVisible = false;
                    fprintFeedbackResetTimer.stop();
                }
                const hasPasswordBuffer = GreeterState.passwordBuffer && GreeterState.passwordBuffer.length > 0;
                if (!GreeterState.passwordSubmitRequested && hasPasswordBuffer)
                    GreeterState.passwordSubmitRequested = true;
                if (GreeterState.passwordSubmitRequested && !root.submitBufferedPassword())
                    GreeterState.passwordSubmitRequested = false;
                return;
            }
            GreeterState.pendingPasswordResponse = false;
            if (!GreeterState.passwordSubmitRequested)
                GreeterState.awaitingExternalAuth = root.greeterExternalAuthAvailable;
        }

        function onStateChanged() {
            if (Greetd.state === GreetdState.Inactive) {
                GreeterState.awaitingExternalAuth = false;
                GreeterState.pendingPasswordResponse = false;
                GreeterState.authPromptText = "";
                GreeterState.passwordSubmitRequested = false;
                root.stopFprintStatusMonitor();
            }
        }

        function onReadyToLaunch() {
            GreeterState.awaitingExternalAuth = false;
            GreeterState.pendingPasswordResponse = false;
            GreeterState.passwordSubmitRequested = false;
            passwordFailureCount = 0;
            clearAuthFeedback();
            resetFingerprintFeedback();
            stopFprintStatusMonitor();
            const sessionCmd = GreeterState.selectedSession || GreeterState.sessionExecs[GreeterState.currentSessionIndex];
            const sessionPath = GreeterState.selectedSessionPath || GreeterState.sessionPaths[GreeterState.currentSessionIndex];
            const sessionDesktopId = GreeterState.selectedSessionDesktopId || GreeterState.sessionDesktopIds[GreeterState.currentSessionIndex] || desktopIdFromPath(sessionPath);
            const sessionDesktopNames = GreeterState.selectedSessionDesktopNames || GreeterState.sessionDesktopNames[GreeterState.currentSessionIndex] || "";
            if (!sessionCmd) {
                GreeterState.pamState = "error";
                GreeterState.authFeedbackMessage = currentAuthMessage();
                placeholderDelay.restart();
                Greetd.cancelSession();
                return;
            }

            GreeterState.unlocking = true;
            launchTimeout.restart();
            if (GreetdSettings.rememberLastSession) {
                GreetdMemory.setLastSession(sessionPath, sessionDesktopId, GreeterState.username);
            } else if (GreetdMemory.lastSessionId || GreetdMemory.lastSessionDesktopId) {
                GreetdMemory.setLastSession("", "");
            }
            if (GreetdSettings.rememberLastUser) {
                GreetdMemory.setLastSuccessfulUser(GreeterState.username);
            } else if (GreetdMemory.lastSuccessfulUser) {
                GreetdMemory.setLastSuccessfulUser("");
            }
            if (root.autoLoginOnSuccess)
                greeterAutoLoginPendingProcess.running = true;
            pendingLaunchCommand = sessionCmd;
            pendingLaunchSessionId = sessionDesktopId;
            pendingLaunchEnv = sessionLaunchEnv(sessionDesktopId, sessionDesktopNames).concat(["DMS_GREETER_AUTH_TIME=" + Math.floor(Date.now() / 1000)]);
            // Said either way: the user's service manager may still hold what the last session was told.
            pendingLaunchEnv.push("DMS_GREETER_AUTO_LOGIN=" + (root.autoLoginOnSuccess ? "1" : "0"));
            if (Quickshell.env("DMS_VOID") === "1")
                pendingLaunchEnv.push("LIBSEAT_BACKEND=logind");
            memoryFlushTimer.restart();
        }

        function onAuthFailure(message) {
            if (Greetd.state === GreetdState.Inactive)
                return;
            GreeterState.awaitingExternalAuth = false;
            GreeterState.pendingPasswordResponse = false;
            GreeterState.passwordSubmitRequested = false;
            stopFprintStatusMonitor();
            launchTimeout.stop();
            GreeterState.unlocking = false;
            if (isLikelyLockoutMessage(message)) {
                GreeterState.pamState = "max";
            } else {
                GreeterState.pamState = "fail";
                passwordFailureCount = passwordFailureCount + 1;
            }
            GreeterState.authFeedbackMessage = currentAuthMessage();
            GreeterState.passwordBuffer = "";
            root.clearInput();
            placeholderDelay.restart();
            Greetd.cancelSession();
        }

        function onError(error) {
            if (Greetd.state === GreetdState.Inactive)
                return;
            GreeterState.awaitingExternalAuth = false;
            GreeterState.pendingPasswordResponse = false;
            GreeterState.passwordSubmitRequested = false;
            stopFprintStatusMonitor();
            launchTimeout.stop();
            GreeterState.unlocking = false;
            GreeterState.pamState = "error";
            GreeterState.authFeedbackMessage = currentAuthMessage();
            GreeterState.passwordBuffer = "";
            root.clearInput();
            placeholderDelay.restart();
            Greetd.cancelSession();
        }
    }

    Timer {
        id: memoryFlushTimer
        interval: memoryFlushDelayMs
        onTriggered: {
            if (!pendingLaunchCommand)
                return;
            const sessionCommand = pendingLaunchCommand;
            const sessionId = pendingLaunchSessionId;
            const launchEnv = pendingLaunchEnv;
            pendingLaunchCommand = "";
            pendingLaunchSessionId = "";
            pendingLaunchEnv = [];
            const sessionArgs = sessionCommand.trim().split(/\s+/);
            const launchArgs = sessionId ? [Quickshell.env("DMS_GREETER_BIN") || "dms-greeter", "launch-session", "--session-id", sessionId] : sessionArgs;
            const needsVoidDbusSession = Quickshell.env("DMS_VOID") === "1" && !Quickshell.env("DBUS_SESSION_BUS_ADDRESS") && sessionArgs[0] !== "dbus-run-session";
            Greetd.launch(needsVoidDbusSession ? ["dbus-run-session"].concat(launchArgs) : launchArgs, launchEnv);
        }
    }

    Timer {
        id: launchTimeout
        interval: Timing.timeout
        onTriggered: {
            if (!GreeterState.unlocking)
                return;
            GreeterState.pendingPasswordResponse = false;
            GreeterState.passwordSubmitRequested = false;
            GreeterState.unlocking = false;
            GreeterState.pamState = "error";
            GreeterState.authFeedbackMessage = currentAuthMessage();
            placeholderDelay.restart();
            Greetd.cancelSession();
        }
    }

    Timer {
        id: placeholderDelay
        interval: Timing.holdLong
        onTriggered: clearAuthFeedback()
    }

    Timer {
        id: fprintFeedbackResetTimer
        interval: Timing.holdLong
        onTriggered: {
            if (root.fprintFailureCount < root.greeterFprintMaxTries)
                root.fprintFeedbackVisible = false;
        }
    }

    Timer {
        id: fprintMonitorStopTimer
        interval: 500
        onTriggered: root.stopFprintStatusMonitor()
    }

    LockPowerMenu {
        id: powerMenu
        expressive: true
        showLogout: false
        powerActionConfirmOverride: SettingsData.powerActionConfirm
        powerActionHoldDurationOverride: SettingsData.powerActionHoldDuration
        powerMenuActionsOverride: SettingsData.powerMenuActions
        powerMenuDefaultActionOverride: SettingsData.powerMenuDefaultAction
        powerMenuGridLayoutOverride: SettingsData.powerMenuGridLayout
        requiredActions: ["poweroff"]
        onClosed: {
            if (isPrimaryScreen)
                Qt.callLater(root.focusInput);
        }
    }

    Rectangle {
        anchors.fill: parent
        z: powerMenu.z + 1
        color: Theme.screenOffColor
        visible: !root.revealed
    }

    Timer {
        interval: root.revealTimeoutMs
        running: !root.revealed
        onTriggered: {
            root.log.warn("Startup state did not settle in time, revealing anyway");
            root.revealed = true;
        }
    }
}
