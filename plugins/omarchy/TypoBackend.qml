import QtQuick
import Quickshell
import Quickshell.Io

Item {
  id: root

  property string customCliPath: ""

  // CLI discovery state
  property string cliPath: ""
  property bool cliAvailable: false
  property bool cliChecked: false
  property string cliError: ""

  // Status machine: "idle" | "capturing" | "processing" | "success" | "error"
  property string status: "idle"
  readonly property bool busy: status === "capturing" || status === "processing"
  property string lastError: ""
  property string lastResult: ""

  // Config & Prompts state
  property bool configLoading: false
  property var config: ({
    autoselect: false,
    copy_result: false,
    ai_provider: "typo",
    default_prompt: "",
    deepseek_api_key: "",
    ollama_model: "",
    slash_prompts: [],
    locale: "en"
  })
  readonly property var slashPrompts: Array.isArray(config.slash_prompts) ? config.slash_prompts : []
  readonly property string defaultPrompt: String(config.default_prompt || "")

  // Auth state
  property bool authLoading: false
  property var authStatus: ({
    logged_in: false,
    email: "",
    name: "",
    avatar_url: "",
    verified: false
  })
  property bool authLoginActive: false
  property string authUserCode: ""
  property string authVerificationUri: ""
  property string authError: ""

  // History state
  property bool historyLoading: false
  property var historyItems: []
  property int historyTotalCount: -1
  property int historyNextPage: 0
  property int historyCurrentPage: 1
  property string historyError: ""

  // Ollama state
  property bool ollamaLoading: false
  property bool ollamaAvailable: false
  property string ollamaHost: "http://localhost:11434"
  property var ollamaModels: []

  signal refineCompleted(string result)
  signal refineFailed(string message)
  signal configUpdated()
  signal authUpdated()
  signal historyUpdated()

  readonly property string pluginDir: {
    var u = String(Qt.resolvedUrl("."))
    if (u.indexOf("file://") === 0) u = u.slice(7)
    if (u.length > 1 && u.charAt(u.length - 1) === "/") u = u.slice(0, -1)
    return u
  }

  Component.onCompleted: checkCli()

  onCustomCliPathChanged: {
    if (cliChecked) checkCli()
  }

  // --- Status timers ---

  Timer {
    id: statusResetTimer
    repeat: false
    onTriggered: {
      if (!root.busy) root.status = "idle"
    }
  }

  Timer {
    id: watchdogTimer
    interval: 60000
    repeat: false
    onTriggered: {
      if (root.busy) {
        if (refineProc.running) refineProc.running = false
        if (quickPickClient.handleTimeout()) return
        root.failRefine("Refine timed out after 60s")
      }
    }
  }

  function beginWorkingStatus(nextStatus, startWatchdog) {
    statusResetTimer.stop()
    root.status = nextStatus
    if (startWatchdog) watchdogTimer.restart()
  }

  function finishWorkingStatus() {
    watchdogTimer.stop()
    if (root.busy) root.status = "idle"
  }

  function setTransientStatus(nextStatus, holdMs) {
    statusResetTimer.stop()
    root.status = nextStatus
    if (holdMs > 0) {
      statusResetTimer.interval = holdMs
      statusResetTimer.start()
    }
  }

  function setExternalStatus(raw) {
    var val = String(raw || "idle").trim().toLowerCase()
    if (val === "processing" || val === "capturing") {
      statusResetTimer.stop()
      root.status = val
      watchdogTimer.restart()
    } else if (val === "success") {
      watchdogTimer.stop()
      root.lastError = ""
      setTransientStatus("success", 1500)
    } else if (val === "error") {
      watchdogTimer.stop()
      setTransientStatus("error", 3000)
    } else {
      watchdogTimer.stop()
      statusResetTimer.stop()
      root.status = "idle"
    }
  }

  function failRefine(message) {
    watchdogTimer.stop()
    var msg = String(message || "Refine failed").trim()
    root.lastError = msg
    setTransientStatus("error", 3000)
    sendErrorNotification(msg)
    root.refineFailed(msg)
  }

  // --- CLI discovery ---

  Process {
    id: probeProc
    running: false
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var found = String(text || "").trim()
        root.cliChecked = true
        if (found.length > 0) {
          root.cliPath = found
          root.cliAvailable = true
          root.cliError = ""
          root.refreshAll()
        } else {
          root.cliPath = ""
          root.cliAvailable = false
          root.cliError = "typo CLI not found (install apps/cli or set CLI path)"
        }
      }
    }
    stderr: StdioCollector { waitForEnd: true }
  }

  function checkCli() {
    if (probeProc.running) return
    var custom = String(root.customCliPath || "").trim()
    var devRelease = root.pluginDir + "/../../cli/target/release/typo"
    var devDebug = root.pluginDir + "/../../cli/target/debug/typo"
    var script = [
      'for cand in "$1" "$(command -v typo 2>/dev/null || true)" "$HOME/.local/bin/typo" "$HOME/.cargo/bin/typo" "$2" "$3"; do',
      '  if [ -n "$cand" ] && [ -x "$cand" ]; then',
      '    out="$("$cand" config path --json 2>/dev/null || true)"',
      '    case "$out" in',
      '      *\'"dir"\'*) printf "%s" "$cand"; exit 0 ;;',
      '    esac',
      '  fi',
      'done',
      'exit 1'
    ].join("\n")
    probeProc.command = ["sh", "-c", script, "typo-probe", custom, devRelease, devDebug]
    probeProc.running = true
  }

  function refreshAll() {
    if (!root.cliAvailable) return
    loadConfig()
    loadAuthStatus(false)
  }

  // --- Dynamic one-shot CLI runner ---

  Component {
    id: oneshotComponent
    Process {
      id: proc
      property var callback: null
      property string outText: ""
      property string errText: ""
      stdout: StdioCollector {
        waitForEnd: true
        onStreamFinished: proc.outText = String(text || "")
      }
      stderr: StdioCollector {
        waitForEnd: true
        onStreamFinished: proc.errText = String(text || "")
      }
      onExited: function(exitCode) {
        var cb = proc.callback
        var out = proc.outText.trim()
        var err = proc.errText.trim()
        proc.destroy()
        if (!cb) return

        var parsed = null
        if (out.length > 0) {
          var lines = out.split(/\r?\n/)
          for (var i = lines.length - 1; i >= 0; i--) {
            var line = lines[i].trim()
            if (!line) continue
            try {
              parsed = JSON.parse(line)
              break
            } catch (e) {}
          }
        }

        if (exitCode === 0) {
          cb(null, parsed, out)
        } else {
          var msg = (parsed && parsed.message) ? String(parsed.message) : (err || out || ("Command failed (exit " + exitCode + ")"))
          var code = (parsed && parsed.code) ? String(parsed.code) : "error"
          cb({ code: code, message: msg, exitCode: exitCode }, parsed, out)
        }
      }
    }
  }

  function runCli(args, callback) {
    if (!root.cliAvailable || !root.cliPath) {
      if (callback) callback({ code: "cli_missing", message: root.cliError || "typo CLI not found" }, null, "")
      return
    }
    var full = [root.cliPath].concat(args).concat(["--json"])
    var p = oneshotComponent.createObject(root, {
      command: full,
      callback: callback || null
    })
    if (p) p.running = true
  }

  // --- Streaming Refine runner ---

  property bool _refineHadTerminalEvent: false

  Process {
    id: refineProc
    running: false
    stdout: SplitParser {
      onRead: function(line) {
        var trimmed = String(line || "").trim()
        if (!trimmed) return
        var ev = null
        try { ev = JSON.parse(trimmed) } catch (e) { return }
        if (!ev || !ev.event) return

        if (ev.event === "capturing") {
          statusResetTimer.stop()
          root.status = "capturing"
        } else if (ev.event === "processing") {
          statusResetTimer.stop()
          root.status = "processing"
        } else if (ev.event === "done") {
          root._refineHadTerminalEvent = true
          watchdogTimer.stop()
          root.lastError = ""
          root.lastResult = String(ev.result || "")
          root.setTransientStatus("success", 1500)
          root.refineCompleted(root.lastResult)
          if (root.authStatus.logged_in) root.loadHistory(1, false)
        } else if (ev.event === "error") {
          root._refineHadTerminalEvent = true
          root.failRefine(ev.message || "Refine failed")
        }
      }
    }
    stderr: StdioCollector {
      id: refineStderr
      waitForEnd: true
    }
    onExited: function(exitCode) {
      if (!root._refineHadTerminalEvent) {
        if (exitCode === 0) {
          watchdogTimer.stop()
          root.lastError = ""
          root.setTransientStatus("success", 1500)
        } else {
          var errMsg = String(refineStderr.text || "").trim()
          root.failRefine(errMsg || ("Refine failed (exit " + exitCode + ")"))
        }
      }
    }
  }

  function runRefine(promptOverride) {
    if (!root.cliAvailable || !root.cliPath) {
      root.failRefine(root.cliError || "typo CLI not found")
      return
    }
    if (root.busy || refineProc.running) {
      return
    }
    root._refineHadTerminalEvent = false
    root.lastError = ""
    statusResetTimer.stop()
    root.status = "capturing"
    watchdogTimer.restart()

    var cmd = [root.cliPath, "refine", "--selection", "--paste", "--json", "--no-notify"]
    var p = String(promptOverride || "").trim()
    if (p.length > 0) {
      cmd.push("--prompt")
      cmd.push(p)
    }
    refineProc.command = cmd
    refineProc.running = true
  }

  // QuickPick capture/refine/paste runner lives in QuickPickClient.qml.
  QuickPickClient {
    id: quickPickClient
    backend: root
  }

  function captureSelection(cb) { quickPickClient.captureSelection(cb) }
  function refineText(inputText, promptOverride, onSuccess, onError) {
    quickPickClient.refineText(inputText, promptOverride, onSuccess, onError)
  }
  function cancelRefineText() { quickPickClient.cancelRefineText() }
  function pasteText(text, windowId, copyAlso, cb) {
    quickPickClient.pasteText(text, windowId, copyAlso, cb)
  }

  // --- Config operations ---

  function loadConfig(cb) {
    if (!root.cliAvailable) {
      if (cb) cb({ message: root.cliError }, null)
      return
    }
    root.configLoading = true
    runCli(["config", "list"], function(err, data) {
      root.configLoading = false
      if (!err && data && typeof data === "object") {
        root.config = data
        root.configUpdated()
      }
      if (cb) cb(err, data)
    })
  }

  function setConfig(key, value, cb) {
    runCli(["config", "set", String(key), String(value)], function(err, data) {
      if (!err) {
        loadConfig(function() {
          if (cb) cb(null, data)
        })
      } else if (cb) {
        cb(err, null)
      }
    })
  }

  // --- Auth operations ---

  function loadAuthStatus(verify, cb) {
    if (!root.cliAvailable) {
      if (cb) cb({ message: root.cliError }, null)
      return
    }
    root.authLoading = true
    var args = ["auth", "status"]
    if (verify) args.push("--verify")
    runCli(args, function(err, data) {
      root.authLoading = false
      if (!err && data && typeof data === "object") {
        root.authStatus = {
          logged_in: data.logged_in === true,
          email: String(data.email || ""),
          name: String(data.name || ""),
          avatar_url: String(data.avatar_url || ""),
          verified: data.verified === true
        }
        root.authUpdated()
      }
      if (cb) cb(err, data)
    })
  }

  property bool _loginHadEvent: false

  Process {
    id: loginProc
    running: false
    stdout: SplitParser {
      onRead: function(line) {
        var trimmed = String(line || "").trim()
        if (!trimmed) return
        var ev = null
        try { ev = JSON.parse(trimmed) } catch (e) { return }
        if (!ev || !ev.event) return

        if (ev.event === "code") {
          root.authUserCode = String(ev.user_code || "")
          root.authVerificationUri = String(ev.verification_uri || "")
          root.authError = ""
        } else if (ev.event === "authenticated") {
          root._loginHadEvent = true
          root.authLoginActive = false
          root.authUserCode = ""
          root.authVerificationUri = ""
          root.authError = ""
          root.authStatus = {
            logged_in: true,
            email: String(ev.email || ""),
            name: String(ev.name || ""),
            avatar_url: String(ev.avatar_url || ""),
            verified: true
          }
          root.authUpdated()
          root.loadConfig()
          root.loadHistory(1, false)
        } else if (ev.event === "error") {
          root._loginHadEvent = true
          root.authLoginActive = false
          root.authError = String(ev.message || "Sign in failed")
        }
      }
    }
    stderr: StdioCollector {
      id: loginStderr
      waitForEnd: true
    }
    onExited: function(exitCode) {
      if (root.authLoginActive) {
        root.authLoginActive = false
        if (exitCode !== 0 && !root._loginHadEvent) {
          var errMsg = String(loginStderr.text || "").trim()
          root.authError = errMsg || "Sign in cancelled or failed"
        }
      }
    }
  }

  function startLogin() {
    if (!root.cliAvailable || !root.cliPath) {
      root.authError = root.cliError || "typo CLI not found"
      return
    }
    if (loginProc.running) return
    root._loginHadEvent = false
    root.authLoginActive = true
    root.authUserCode = ""
    root.authVerificationUri = ""
    root.authError = ""
    loginProc.command = [root.cliPath, "auth", "login", "--json"]
    loginProc.running = true
  }

  function cancelLogin() {
    if (loginProc.running) loginProc.running = false
    root.authLoginActive = false
    root.authUserCode = ""
    root.authVerificationUri = ""
    root.authError = ""
  }

  function logout(cb) {
    runCli(["auth", "logout"], function(err, data) {
      if (!err) {
        root.authStatus = { logged_in: false, email: "", name: "", avatar_url: "", verified: false }
        root.historyItems = []
        root.historyTotalCount = -1
        root.historyNextPage = 0
        root.authUpdated()
        root.historyUpdated()
      }
      if (cb) cb(err, data)
    })
  }

  // --- Prompts operations ---

  function saveDefaultPrompt(value, cb) {
    runCli(["prompts", "default", String(value)], function(err, data) {
      if (!err) {
        loadConfig(function() { if (cb) cb(null, data) })
      } else if (cb) {
        cb(err, null)
      }
    })
  }

  function addPrompt(key, value, aliases, cb) {
    var args = ["prompts", "add", "--key", String(key), "--value", String(value)]
    if (Array.isArray(aliases)) {
      for (var i = 0; i < aliases.length; i++) {
        var a = String(aliases[i] || "").trim()
        if (a.length > 0) {
          args.push("--alias")
          args.push(a)
        }
      }
    }
    runCli(args, function(err, data) {
      if (!err) {
        loadConfig(function() { if (cb) cb(null, data) })
      } else if (cb) {
        cb(err, null)
      }
    })
  }

  function updatePrompt(target, key, value, aliases, cb) {
    var args = ["prompts", "update", String(target), "--key", String(key), "--value", String(value)]
    if (Array.isArray(aliases)) {
      if (aliases.length === 0) {
        args.push("--alias")
        args.push("")
      } else {
        for (var i = 0; i < aliases.length; i++) {
          var a = String(aliases[i] || "").trim()
          if (a.length > 0) {
            args.push("--alias")
            args.push(a)
          }
        }
      }
    }
    runCli(args, function(err, data) {
      if (!err) {
        loadConfig(function() { if (cb) cb(null, data) })
      } else if (cb) {
        cb(err, null)
      }
    })
  }

  function deletePrompt(target, cb) {
    runCli(["prompts", "delete", String(target)], function(err, data) {
      if (!err) {
        loadConfig(function() { if (cb) cb(null, data) })
      } else if (cb) {
        cb(err, null)
      }
    })
  }

  function syncPrompts(cb) {
    runCli(["prompts", "sync"], function(err, data) {
      if (!err) {
        loadConfig(function() { if (cb) cb(null, data) })
      } else if (cb) {
        cb(err, null)
      }
    })
  }

  // --- History operations ---

  function loadHistory(page, append, cb) {
    if (!root.cliAvailable) {
      if (cb) cb({ message: root.cliError }, null)
      return
    }
    var targetPage = page && page > 0 ? page : 1
    root.historyLoading = true
    root.historyError = ""
    runCli(["history", "list", "--page", String(targetPage)], function(err, data) {
      root.historyLoading = false
      if (err) {
        root.historyError = err.message || "Failed to load history"
        if (!append) root.historyItems = []
      } else if (data && typeof data === "object") {
        var list = Array.isArray(data.completions) ? data.completions : []
        root.historyItems = append ? root.historyItems.concat(list) : list
        root.historyTotalCount = (typeof data.total_count === "number") ? data.total_count : root.historyItems.length
        root.historyNextPage = (typeof data.next_page === "number") ? data.next_page : 0
        root.historyCurrentPage = targetPage
        root.historyUpdated()
      }
      if (cb) cb(err, data)
    })
  }

  function deleteHistory(id, cb) {
    runCli(["history", "delete", String(id)], function(err, data) {
      if (!err) {
        var next = []
        for (var i = 0; i < root.historyItems.length; i++) {
          if (String(root.historyItems[i].id) !== String(id)) {
            next.push(root.historyItems[i])
          }
        }
        root.historyItems = next
        if (root.historyTotalCount > 0) root.historyTotalCount -= 1
        root.historyUpdated()
      }
      if (cb) cb(err, data)
    })
  }

  // --- Ollama operations ---

  function loadOllama(cb) {
    if (!root.cliAvailable) {
      if (cb) cb()
      return
    }
    root.ollamaLoading = true
    runCli(["ollama", "status"], function(err, data) {
      if (!err && data && typeof data === "object") {
        root.ollamaAvailable = data.available === true
        root.ollamaHost = String(data.host || "http://localhost:11434")
      } else {
        root.ollamaAvailable = false
      }
      if (root.ollamaAvailable) {
        runCli(["ollama", "models"], function(mErr, mData) {
          root.ollamaLoading = false
          root.ollamaModels = (!mErr && Array.isArray(mData)) ? mData : []
          if (cb) cb()
        })
      } else {
        root.ollamaLoading = false
        root.ollamaModels = []
        if (cb) cb()
      }
    })
  }

  // --- System helpers ---

  Component {
    id: fireAndForgetComponent
    Process {
      onExited: destroy()
    }
  }

  function copyText(text) {
    var p = fireAndForgetComponent.createObject(root, {
      command: ["sh", "-c", 'printf "%s" "$1" | wl-copy', "typo-copy", String(text || "")]
    })
    if (p) p.running = true
  }

  function sendErrorNotification(message) {
    var body = String(message || "Refine failed").trim()
    if (!body) return
    var p = fireAndForgetComponent.createObject(root, {
      command: ["notify-send", "-a", "Typo", "-u", "normal", "-i", "dialog-warning", "Typo", body]
    })
    if (p) p.running = true
  }

  function openUrl(url) {
    var u = String(url || "").trim()
    if (!u) return
    var p = fireAndForgetComponent.createObject(root, {
      command: ["xdg-open", u]
    })
    if (p) p.running = true
  }
}
