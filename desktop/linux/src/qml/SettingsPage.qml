import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as C

FocusScope {
    id: page

    objectName: "page"
    readonly property string pathLabel: settings.displayPath
    readonly property string hints: qsTr("j/k move · space toggle · ↵ edit · 1–4 switch tab · ? keys · q close")
    property Component headerActions: Component {
        Button {
            small: true
            text: qsTr("Open in $EDITOR")
            onClicked: {
                if (!platform.openInEditor(settings.settingsPath))
                    window.toast(qsTr("Couldn't open an editor"))
            }
        }
    }

    property Item cursor: null
    property string shortcutDesktop: ["hyprland", "sway", "kde", "gnome"].indexOf(platform.desktop) >= 0 ? platform.desktop : "gnome"
    property string hyprlandFormat: "lua"
    property string gnomeResult
    property bool codeCopied: false

    readonly property var navRows: [rowSession, rowAutoselect, rowCopy, rowStatus, rowProvider, rowOllama,
                                    rowDeepseek, rowDeepseekModel, rowBailian, rowBailianModel,
                                    rowCustomUrl, rowCustomModel, rowCustomKey, rowSyncHistory,
                                    rowLanguage, rowAccount, rowPicker, rowRecheck]
                                   .filter(function(r) { return r.visible })

    readonly property string hyprlandLua:
        "o.bind(\"CTRL + SHIFT + X\", \"Typo: refine selection\", \"typo refine -s -p\", { release = true })\n"
        + "o.bind(\"CTRL + SHIFT + SLASH\", \"Typo: quick pick\", \"typo pick\", { release = true })"
    readonly property string hyprlandConf:
        "bind = CTRL SHIFT, X, exec, typo refine -s -p\n"
        + "bind = CTRL SHIFT, SLASH, exec, typo pick\n"
        + "windowrule = float, class:^(typo-pick)$\n"
        + "windowrule = center, class:^(typo-pick)$"
    readonly property string swayConfig:
        "bindsym Ctrl+Shift+x exec typo refine -s -p\n"
        + "bindsym Ctrl+Shift+slash exec typo pick\n"
        + "for_window [app_id=\"typo-pick\"] floating enable"

    function scrollTo(fraction) {
        flick.contentY = Math.max(0, fraction * (flick.contentHeight - flick.height))
    }
    function ensureVisible(item) {
        if (!item)
            return
        var y = item.mapToItem(flick.contentItem, 0, 0).y
        if (y < flick.contentY + 8)
            flick.contentY = Math.max(0, y - 16)
        else if (y + item.height > flick.contentY + flick.height - 8)
            flick.contentY = Math.min(flick.contentHeight - flick.height, y + item.height - flick.height + 16)
    }
    function moveCursor(delta) {
        var rows = navRows
        if (rows.length === 0)
            return
        var i = rows.indexOf(cursor)
        i = i < 0 ? 0 : Math.max(0, Math.min(rows.length - 1, i + delta))
        cursor = rows[i]
        ensureVisible(cursor)
    }
    function isCurrent(row) {
        return page.activeFocus && page.cursor === row
    }

    Component.onCompleted: cursor = rowSession
    onActiveFocusChanged: if (activeFocus && doctor.loaded === false && !doctor.loading && cli.available) doctor.run()

    Keys.onPressed: function(event) {
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier))
            return
        var handled = true
        if (event.text === "j" || event.key === Qt.Key_Down)
            moveCursor(1)
        else if (event.text === "k" || event.key === Qt.Key_Up)
            moveCursor(-1)
        else if (event.text === "g")
            moveCursor(-1000)
        else if (event.text === "G")
            moveCursor(1000)
        else if ((event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && cursor)
            cursor.activated()
        else
            handled = false
        event.accepted = handled
    }

    Flickable {
        id: flick
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: grid.implicitHeight + 36
        boundsBehavior: Flickable.StopAtBounds
        C.ScrollBar.vertical: C.ScrollBar { policy: C.ScrollBar.AsNeeded }
        Behavior on contentY {
            enabled: !screenshotMode
            NumberAnimation { duration: theme.motion; easing.type: Easing.OutCubic }
        }

        GridLayout {
            id: grid
            x: 20
            y: 14
            width: flick.width - 40
            columns: width >= 820 ? 2 : 1
            columnSpacing: 20
            rowSpacing: 0

            // ---------------------------------------------------------------- left
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                spacing: 6

                Caption { text: qsTr("Behaviour"); Layout.topMargin: 4; Layout.leftMargin: 4 }
                GroupCard {
                    FormRow {
                        id: rowSession
                        title: qsTr("Start with session")
                        description: qsTr("Open this window when you log in (XDG autostart)")
                        current: page.isCurrent(rowSession)
                        onActivated: sessionToggle.toggle()
                        Toggle {
                            id: sessionToggle
                            checked: platform.autostart
                            onToggled: function(on) { platform.autostart = on }
                        }
                    }
                    FormRow {
                        id: rowAutoselect
                        title: qsTr("Auto select")
                        description: qsTr("Select all first when nothing is selected")
                        current: page.isCurrent(rowAutoselect)
                        onActivated: autoToggle.toggle()
                        Toggle {
                            id: autoToggle
                            checked: settings.autoselect
                            onToggled: function(on) { settings.setBool("autoselect", on) }
                        }
                    }
                    FormRow {
                        id: rowCopy
                        title: qsTr("Copy result")
                        description: qsTr("Also put the result on the clipboard")
                        divider: false
                        current: page.isCurrent(rowCopy)
                        onActivated: copyToggle.toggle()
                        Toggle {
                            id: copyToggle
                            checked: settings.copyResult
                            onToggled: function(on) { settings.setBool("copy_result", on) }
                        }
                    }
                }

                Caption { text: qsTr("Status"); Layout.topMargin: 14; Layout.leftMargin: 4 }
                GroupCard {
                    FormRow {
                        id: rowStatus
                        title: qsTr("Show status in")
                        description: qsTr("Progress while a selection is rewritten")
                        divider: false
                        current: page.isCurrent(rowStatus)
                        onActivated: statusChoice.next()
                        Segmented {
                            id: statusChoice
                            small: true
                            value: settings.status
                            options: [{ value: "auto", label: qsTr("Auto") },
                                      { value: "notify", label: qsTr("Notifications") },
                                      { value: "off", label: qsTr("Off") }]
                            onActivated: function(v) { settings.set("status", v) }
                        }
                    }
                }

                Caption { text: qsTr("Provider"); Layout.topMargin: 14; Layout.leftMargin: 4 }
                GroupCard {
                    FormRow {
                        id: rowProvider
                        title: qsTr("AI provider")
                        description: settings.aiProvider === "typo" ? qsTr("Typo Cloud, needs sign-in")
                                   : settings.aiProvider === "deepseek" ? qsTr("DeepSeek API with your own key")
                                   : settings.aiProvider === "bailian" ? qsTr("Alibaba Bailian (DashScope) with your own key")
                                   : settings.aiProvider === "ollama" ? qsTr("Local models through Ollama")
                                   : qsTr("Custom OpenAI-compatible endpoint")
                        divider: false
                        current: page.isCurrent(rowProvider)
                        onActivated: providerChoice.next()
                    }
                    Segmented {
                        id: providerChoice
                        Layout.bottomMargin: 12
                        small: true
                        value: settings.aiProvider
                        options: [{ value: "typo", label: "typo" },
                                  { value: "deepseek", label: "deepseek" },
                                  { value: "bailian", label: "bailian" },
                                  { value: "ollama", label: "ollama" },
                                  { value: "custom", label: "custom" }]
                        onActivated: function(v) { settings.set("ai_provider", v) }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: theme.border
                    }
                    FormRow {
                        id: rowOllama
                        visible: settings.aiProvider === "ollama"
                        title: qsTr("Ollama model")
                        description: qsTr("Leave empty for the CLI default")
                        current: page.isCurrent(rowOllama)
                        onActivated: ollamaField.forceActiveFocus()
                        TextField {
                            id: ollamaField
                            width: Math.round(theme.fontMd * 12)
                            mono: true
                            placeholderText: "llama3.2"
                            text: settings.ollamaModel
                            onEditingFinished: if (text !== settings.ollamaModel) settings.set("ollama_model", text)
                        }
                    }
                    FormRow {
                        id: rowDeepseek
                        visible: settings.aiProvider === "deepseek"
                        title: qsTr("DeepSeek API key")
                        description: settings.deepseekKeySet ? qsTr("Saved in auth.json · type to replace") : qsTr("Stored in auth.json, never shown again")
                        current: page.isCurrent(rowDeepseek)
                        onActivated: deepseekField.forceActiveFocus()
                        TextField {
                            id: deepseekField
                            width: Math.round(theme.fontMd * 12)
                            mono: true
                            echoMode: TextInput.Password
                            placeholderText: settings.deepseekKeySet ? "••••••••" : "sk-…"
                            onAccepted: {
                                if (text !== "") {
                                    settings.set("deepseek_api_key", text)
                                    text = ""
                                    window.toast(qsTr("API key saved"))
                                }
                                page.forceActiveFocus()
                            }
                        }
                    }
                    FormRow {
                        id: rowDeepseekModel
                        visible: settings.aiProvider === "deepseek"
                        title: qsTr("DeepSeek model")
                        description: qsTr("Leave empty for deepseek-chat")
                        current: page.isCurrent(rowDeepseekModel)
                        onActivated: deepseekModelField.forceActiveFocus()
                        TextField {
                            id: deepseekModelField
                            width: Math.round(theme.fontMd * 12)
                            mono: true
                            placeholderText: "deepseek-chat"
                            text: settings.deepseekModel
                            onEditingFinished: if (text.trim() !== settings.deepseekModel) settings.set("deepseek_model", text.trim())
                        }
                    }
                    FormRow {
                        id: rowBailian
                        visible: settings.aiProvider === "bailian"
                        title: qsTr("Alibaba Bailian API key")
                        description: settings.bailianKeySet ? qsTr("Saved in auth.json · type to replace") : qsTr("Stored in auth.json, never shown again")
                        current: page.isCurrent(rowBailian)
                        onActivated: bailianField.forceActiveFocus()
                        TextField {
                            id: bailianField
                            width: Math.round(theme.fontMd * 12)
                            mono: true
                            echoMode: TextInput.Password
                            placeholderText: settings.bailianKeySet ? "••••••••" : "sk-…"
                            onAccepted: {
                                if (text !== "") {
                                    settings.set("bailian_api_key", text)
                                    text = ""
                                    window.toast(qsTr("API key saved"))
                                }
                                page.forceActiveFocus()
                            }
                        }
                    }
                    FormRow {
                        id: rowBailianModel
                        visible: settings.aiProvider === "bailian"
                        title: qsTr("Alibaba Bailian model")
                        description: qsTr("Leave empty for qwen-plus")
                        current: page.isCurrent(rowBailianModel)
                        onActivated: bailianModelField.forceActiveFocus()
                        TextField {
                            id: bailianModelField
                            width: Math.round(theme.fontMd * 12)
                            mono: true
                            placeholderText: "qwen-plus"
                            text: settings.bailianModel
                            onEditingFinished: if (text.trim() !== settings.bailianModel) settings.set("bailian_model", text.trim())
                        }
                    }
                    FormRow {
                        id: rowCustomUrl
                        visible: settings.aiProvider === "custom"
                        title: qsTr("Base URL")
                        description: qsTr("OpenAI-compatible endpoint")
                        current: page.isCurrent(rowCustomUrl)
                        onActivated: customUrlField.forceActiveFocus()
                        TextField {
                            id: customUrlField
                            width: Math.round(theme.fontMd * 12)
                            mono: true
                            placeholderText: "https://api.openai.com/v1"
                            text: settings.customBaseUrl
                            onEditingFinished: if (text.trim() !== settings.customBaseUrl) settings.set("custom_base_url", text.trim())
                        }
                    }
                    FormRow {
                        id: rowCustomModel
                        visible: settings.aiProvider === "custom"
                        title: qsTr("Model")
                        description: qsTr("Model name sent to the endpoint")
                        current: page.isCurrent(rowCustomModel)
                        onActivated: customModelField.forceActiveFocus()
                        TextField {
                            id: customModelField
                            width: Math.round(theme.fontMd * 12)
                            mono: true
                            placeholderText: "gpt-4o-mini"
                            text: settings.customModel
                            onEditingFinished: if (text.trim() !== settings.customModel) settings.set("custom_model", text.trim())
                        }
                    }
                    FormRow {
                        id: rowCustomKey
                        visible: settings.aiProvider === "custom"
                        title: qsTr("API key")
                        description: settings.customKeySet ? qsTr("Saved in auth.json · optional, type to replace") : qsTr("Optional · stored in auth.json")
                        current: page.isCurrent(rowCustomKey)
                        onActivated: customKeyField.forceActiveFocus()
                        TextField {
                            id: customKeyField
                            width: Math.round(theme.fontMd * 12)
                            mono: true
                            echoMode: TextInput.Password
                            placeholderText: settings.customKeySet ? "••••••••" : qsTr("Optional")
                            onAccepted: {
                                settings.set("custom_api_key", text)
                                text = ""
                                window.toast(qsTr("API key saved"))
                                page.forceActiveFocus()
                            }
                        }
                    }
                    FormRow {
                        id: rowSyncHistory
                        visible: settings.aiProvider !== "typo"
                        title: qsTr("Sync direct refinements")
                        description: auth.loggedIn
                                   ? (settings.syncHistory
                                      ? qsTr("Requests go directly to this provider and sync asynchronously to your account")
                                      : qsTr("Requests go directly to this provider and are not sent to Typo Cloud"))
                                   : qsTr("Direct connection · sign in to sync refinement history across devices")
                        current: page.isCurrent(rowSyncHistory)
                        onActivated: if (auth.loggedIn) syncHistoryToggle.toggle()
                        Toggle {
                            id: syncHistoryToggle
                            enabled: auth.loggedIn
                            checked: settings.syncHistory
                            onToggled: function(on) { settings.setBool("sync_history", on) }
                        }
                    }
                    FormRow {
                        title: qsTr("Appearance")
                        description: qsTr("Colours and fonts follow the system")
                        Tag { text: qsTr("follow system"); plain: true }
                    }
                    FormRow {
                        id: rowLanguage
                        title: qsTr("Language")
                        description: qsTr("Auto follows LANG")
                        divider: false
                        current: page.isCurrent(rowLanguage)
                        onActivated: languageChoice.next()
                        Segmented {
                            id: languageChoice
                            small: true
                            value: settings.locale === "zh-CN" || settings.locale === "en" ? settings.locale : "auto"
                            options: [{ value: "auto", label: qsTr("Auto") },
                                      { value: "en", label: "English" },
                                      { value: "zh-CN", label: "中文" }]
                            onActivated: function(v) { settings.set("locale", v) }
                        }
                    }
                }

                Caption { text: qsTr("Account"); Layout.topMargin: 14; Layout.leftMargin: 4 }
                GroupCard {
                    FormRow {
                        id: rowAccount
                        visible: !auth.signingIn
                        divider: auth.error !== ""
                        title: !auth.known ? qsTr("Checking…") : auth.loggedIn ? (auth.email || qsTr("Signed in")) : qsTr("Not signed in")
                        description: auth.loggedIn ? qsTr("Typo Cloud · history and prompt sync") : qsTr("Sign in to use Typo Cloud and sync prompts")
                        current: page.isCurrent(rowAccount)
                        onActivated: auth.loggedIn ? auth.logout() : auth.login()
                        Spinner { visible: auth.busy; anchors.verticalCenter: parent.verticalCenter }
                        Button {
                            small: true
                            visible: auth.known
                            kind: auth.loggedIn ? "outline" : "primary"
                            text: auth.loggedIn ? qsTr("Sign out") : qsTr("Sign in")
                            enabled: !auth.busy
                            onClicked: auth.loggedIn ? auth.logout() : auth.login()
                        }
                    }

                    // Device sign-in in progress.
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 14
                        Layout.bottomMargin: 14
                        visible: auth.signingIn
                        spacing: 10

                        Label {
                            Layout.fillWidth: true
                            text: auth.userCode !== "" ? qsTr("Enter this code in your browser") : qsTr("Requesting a sign-in code…")
                            font.weight: Font.Medium
                        }
                        RowLayout {
                            visible: auth.userCode !== ""
                            spacing: 12
                            Rectangle {
                                implicitWidth: codeLabel.implicitWidth + 28
                                implicitHeight: codeLabel.implicitHeight + 14
                                radius: 8
                                color: theme.sunken
                                border.width: 1
                                border.color: theme.borderStrong
                                Label {
                                    id: codeLabel
                                    anchors.centerIn: parent
                                    text: auth.userCode
                                    mono: true
                                    font.pixelSize: theme.fontXl
                                    font.weight: Font.Bold
                                    font.letterSpacing: 3
                                }
                            }
                            Button {
                                small: true
                                text: page.codeCopied ? qsTr("Copied") : qsTr("Copy")
                                onClicked: {
                                    platform.copyText(auth.userCode)
                                    page.codeCopied = true
                                    codeTimer.restart()
                                }
                            }
                            Timer {
                                id: codeTimer
                                interval: 1400
                                onTriggered: page.codeCopied = false
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Spinner {}
                            Label {
                                Layout.fillWidth: true
                                text: qsTr("Waiting for confirmation…")
                                tone: "muted"
                                font.pixelSize: theme.fontSm
                                elide: Text.ElideRight
                            }
                            Button {
                                small: true
                                kind: "ghost"
                                visible: auth.verificationUri !== ""
                                text: qsTr("Open browser")
                                onClicked: platform.openUrl(auth.verificationUri)
                            }
                            Button {
                                small: true
                                text: qsTr("Cancel")
                                onClicked: auth.cancelLogin()
                            }
                        }
                    }

                    Label {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        Layout.bottomMargin: 10
                        visible: auth.error !== "" && !auth.signingIn
                        text: auth.error
                        tone: "danger"
                        font.pixelSize: theme.fontSm
                        wrapMode: Text.Wrap
                    }
                }

                Caption { text: qsTr("Picker"); Layout.topMargin: 14; Layout.leftMargin: 4 }
                GroupCard {
                    verticalPadding: 0
                    FormRow {
                        id: rowPicker
                        title: qsTr("Quick pick command")
                        description: qsTr("Any dmenu-style program; {prompt} becomes the context label")
                        divider: false
                        current: page.isCurrent(rowPicker)
                        onActivated: pickerField.forceActiveFocus()
                    }
                    TextField {
                        id: pickerField
                        Layout.fillWidth: true
                        mono: true
                        text: settings.picker
                        onEditingFinished: if (text.trim() !== settings.picker) settings.set("picker", text.trim())
                    }
                    Flow {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        Layout.bottomMargin: 14
                        spacing: 6
                        Repeater {
                            model: [{ label: "typo-gui", command: "typo-gui --pick -p {prompt}" },
                                    { label: "fuzzel", command: "fuzzel --dmenu --prompt {prompt}" },
                                    { label: "rofi", command: "rofi -dmenu -p {prompt}" }]
                            Button {
                                small: true
                                kind: settings.picker === modelData.command ? "outline" : "ghost"
                                text: (settings.picker === modelData.command ? "● " : "") + modelData.label
                                onClicked: {
                                    pickerField.text = modelData.command
                                    settings.set("picker", modelData.command)
                                }
                            }
                        }
                    }
                }
            }

            // ---------------------------------------------------------------- right
            ColumnLayout {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                Layout.topMargin: grid.columns === 1 ? 14 : 0
                spacing: 6

                Caption { text: qsTr("Shortcuts"); Layout.topMargin: 4; Layout.leftMargin: 4 }
                GroupCard {
                    Label {
                        Layout.fillWidth: true
                        Layout.topMargin: 12
                        text: qsTr("Global shortcuts are bound by your desktop, not by this window. Point them at these commands:")
                        tone: "muted"
                        font.pixelSize: theme.fontSm
                        wrapMode: Text.Wrap
                    }
                    FormRow {
                        title: qsTr("Refine selection")
                        description: "typo refine -s -p"
                        descriptionMono: true
                        KeyCombo { keys: ["Ctrl", "Shift", "X"]; small: true }
                    }
                    FormRow {
                        title: qsTr("Quick pick")
                        description: "typo pick"
                        descriptionMono: true
                        divider: false
                        KeyCombo { keys: ["Ctrl", "Shift", "/"]; small: true }
                    }

                    Rectangle { Layout.fillWidth: true; height: 1; color: theme.border }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 12
                        spacing: 8
                        Segmented {
                            small: true
                            value: page.shortcutDesktop
                            options: [{ value: "hyprland", label: "Hyprland" },
                                      { value: "sway", label: "Sway" },
                                      { value: "kde", label: "KDE" },
                                      { value: "gnome", label: "GNOME" }]
                            onActivated: function(v) { page.shortcutDesktop = v }
                        }
                        Item { Layout.fillWidth: true }
                        Label {
                            visible: page.shortcutDesktop === platform.desktop
                            text: qsTr("this desktop")
                            tone: "faint"
                            font.pixelSize: theme.fontXs
                        }
                    }

                    // Hyprland
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 10
                        Layout.bottomMargin: 14
                        visible: page.shortcutDesktop === "hyprland"
                        spacing: 8
                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                Layout.fillWidth: true
                                text: page.hyprlandFormat === "lua" ? "~/.config/hypr/bindings.lua" : "~/.config/hypr/hyprland.conf"
                                mono: true
                                tone: "muted"
                                font.pixelSize: theme.fontXs
                                elide: Text.ElideMiddle
                            }
                            Segmented {
                                small: true
                                value: page.hyprlandFormat
                                options: [{ value: "lua", label: "Lua" }, { value: "conf", label: "hyprland.conf" }]
                                onActivated: function(v) { page.hyprlandFormat = v }
                            }
                        }
                        CodeLine {
                            Layout.fillWidth: true
                            text: page.hyprlandFormat === "lua" ? page.hyprlandLua : page.hyprlandConf
                        }
                        Label {
                            Layout.fillWidth: true
                            visible: page.hyprlandFormat === "lua"
                            text: qsTr("The picker window is typo-pick; float it with the window rules from the hyprland.conf tab.")
                            tone: "faint"
                            font.pixelSize: theme.fontXs + 1
                            wrapMode: Text.Wrap
                        }
                    }

                    // Sway
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 10
                        Layout.bottomMargin: 14
                        visible: page.shortcutDesktop === "sway"
                        spacing: 8
                        Label {
                            text: "~/.config/sway/config"
                            mono: true
                            tone: "muted"
                            font.pixelSize: theme.fontXs
                        }
                        CodeLine {
                            Layout.fillWidth: true
                            text: page.swayConfig
                        }
                    }

                    // KDE
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 10
                        Layout.bottomMargin: 14
                        visible: page.shortcutDesktop === "kde"
                        spacing: 6
                        Repeater {
                            model: [qsTr("Open System Settings → Keyboard → Shortcuts."),
                                    qsTr("Click Add New → Command or Script…"),
                                    qsTr("Command: typo refine -s -p, then record Ctrl+Shift+X."),
                                    qsTr("Repeat with typo pick and Ctrl+Shift+/.")]
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 10
                                Label {
                                    Layout.alignment: Qt.AlignTop
                                    text: (index + 1) + "."
                                    mono: true
                                    tone: "faint"
                                    font.pixelSize: theme.fontSm
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: modelData
                                    font.pixelSize: theme.fontSm
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                    }

                    // GNOME
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 10
                        Layout.bottomMargin: 14
                        visible: page.shortcutDesktop === "gnome"
                        spacing: 8
                        Label {
                            Layout.fillWidth: true
                            text: qsTr("Adds two custom shortcuts under Settings → Keyboard → Custom Shortcuts. Existing shortcuts are kept; running it again only updates Typo's.")
                            tone: "muted"
                            font.pixelSize: theme.fontSm
                            wrapMode: Text.Wrap
                        }
                        RowLayout {
                            spacing: 10
                            Button {
                                small: true
                                kind: "primary"
                                text: qsTr("Add to GNOME shortcuts")
                                onClicked: {
                                    var error = platform.installGnomeShortcuts()
                                    page.gnomeResult = error === "" ? "ok" : error
                                }
                            }
                            Label {
                                Layout.fillWidth: true
                                visible: page.gnomeResult !== ""
                                text: page.gnomeResult === "ok" ? qsTr("✓ Added Ctrl+Shift+X and Ctrl+Shift+/") : page.gnomeResult
                                tone: page.gnomeResult === "ok" ? "ok" : "danger"
                                font.pixelSize: theme.fontSm
                                wrapMode: Text.Wrap
                            }
                        }
                    }
                }

                Caption { text: qsTr("System"); Layout.topMargin: 14; Layout.leftMargin: 4 }
                GroupCard {
                    FormRow {
                        id: rowRecheck
                        title: doctor.loaded ? [doctor.desktop, doctor.session].filter(function(s) { return s }).join(" · ") : qsTr("typo doctor")
                        description: doctor.loaded ? doctor.distroName + (doctor.packageManager ? " · " + doctor.packageManager : "") : doctor.error
                        divider: doctor.checks.length > 0
                        current: page.isCurrent(rowRecheck)
                        onActivated: doctor.run()
                        Spinner { visible: doctor.loading; anchors.verticalCenter: parent.verticalCenter }
                        Button {
                            small: true
                            text: qsTr("Re-check")
                            enabled: !doctor.loading
                            onClicked: doctor.run()
                        }
                    }
                    Repeater {
                        model: doctor.checks
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 9
                                Layout.bottomMargin: modelData.fix ? 0 : 9
                                spacing: 10
                                Label {
                                    Layout.alignment: Qt.AlignBaseline
                                    Layout.preferredWidth: Math.round(theme.fontMd * 1.1)
                                    text: modelData.ok ? "✓" : modelData.required ? "✗" : "!"
                                    tone: modelData.ok ? "ok" : modelData.required ? "danger" : "warn"
                                    mono: true
                                    font.weight: Font.Bold
                                }
                                Label {
                                    Layout.alignment: Qt.AlignBaseline
                                    Layout.preferredWidth: Math.round(theme.fontCode * 8.5)
                                    text: modelData.id
                                    mono: true
                                    font.pixelSize: theme.fontXs + 1
                                }
                                Label {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignBaseline
                                    text: modelData.detail
                                    tone: "muted"
                                    font.pixelSize: theme.fontSm
                                    wrapMode: Text.Wrap
                                }
                            }
                            CodeLine {
                                Layout.fillWidth: true
                                Layout.bottomMargin: 10
                                visible: modelData.fix !== ""
                                text: modelData.fix
                            }
                            Rectangle {
                                Layout.fillWidth: true
                                height: 1
                                color: theme.border
                                visible: index < doctor.checks.length - 1
                            }
                        }
                    }
                }

                Caption { text: qsTr("Logs"); Layout.topMargin: 14; Layout.leftMargin: 4 }
                GroupCard {
                    Label {
                        Layout.fillWidth: true
                        Layout.topMargin: 12
                        text: qsTr("There is no background service: shortcuts run the CLI directly. To debug, run it in a terminal:")
                        tone: "muted"
                        font.pixelSize: theme.fontSm
                        wrapMode: Text.Wrap
                    }
                    CodeLine {
                        Layout.fillWidth: true
                        Layout.topMargin: 8
                        text: "$ typo doctor"
                    }
                    CodeLine {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        Layout.bottomMargin: 14
                        text: "$ typo --help"
                    }
                }
            }
        }
    }
}
