import QtQuick
import Quickshell.Io

// QuickPick CLI operations (capture -> refineText -> pasteText) for TypoBackend.qml.
Item {
  id: root

  required property var backend

  readonly property bool running: qpRefineProc.running

  property var _successCb: null
  property var _errorCb: null
  property bool _hadTerminalEvent: false
  property bool _cancelled: false

  Process {
    id: qpRefineProc
    running: false
    stdout: SplitParser {
      onRead: function(line) {
        if (root._cancelled) return
        var trimmed = String(line || "").trim()
        if (!trimmed) return
        var ev = null
        try { ev = JSON.parse(trimmed) } catch (e) { return }
        if (!ev || !ev.event) return

        if (ev.event === "processing") {
          root.backend.beginWorkingStatus("processing")
        } else if (ev.event === "done") {
          root._hadTerminalEvent = true
          root.backend.finishWorkingStatus()
          root.backend.lastError = ""
          root.backend.lastResult = String(ev.result || "")
          var okCb = root._successCb
          root._successCb = null
          root._errorCb = null
          if (root.backend.authStatus.logged_in) root.backend.loadHistory(1, false)
          if (okCb) okCb(root.backend.lastResult, ev)
        } else if (ev.event === "error") {
          root._hadTerminalEvent = true
          root.backend.finishWorkingStatus()
          var msg = String(ev.message || "Refine failed")
          var errCb = root._errorCb
          root._successCb = null
          root._errorCb = null
          if (errCb) errCb(msg)
        }
      }
    }
    stderr: StdioCollector {
      id: qpRefineStderr
      waitForEnd: true
    }
    onExited: function(exitCode) {
      if (root._cancelled) {
        root._cancelled = false
        return
      }
      if (!root._hadTerminalEvent) {
        root.backend.finishWorkingStatus()
        var errCb = root._errorCb
        root._successCb = null
        root._errorCb = null
        var errMsg = String(qpRefineStderr.text || "").trim()
        if (errCb) errCb(errMsg || ("Refine failed (exit " + exitCode + ")"))
      }
    }
  }

  function handleTimeout() {
    if (!qpRefineProc.running) return false
    var errCb = root._errorCb
    root._cancelled = true
    root._successCb = null
    root._errorCb = null
    qpRefineProc.running = false
    root.backend.finishWorkingStatus()
    if (errCb) errCb("Refine timed out after 60s")
    return true
  }

  function captureSelection(cb) {
    if (!root.backend.cliAvailable || !root.backend.cliPath) {
      var missingMsg = root.backend.cliError || "typo CLI not found"
      root.backend.failRefine(missingMsg)
      if (cb) cb({ code: "cli_missing", message: missingMsg }, null)
      return
    }
    if (root.backend.busy || qpRefineProc.running) {
      if (cb) cb({ code: "busy", message: "Typo is busy" }, null)
      return
    }
    root.backend.beginWorkingStatus("capturing")
    root.backend.runCli(["capture"], function(err, data) {
      if (err || !data || !String(data.text || "").trim()) {
        var msg = (err && err.message) ? err.message : "No text selected."
        root.backend.failRefine(msg)
        if (cb) cb(err || { code: "empty_selection", message: msg }, null)
        return
      }
      root.backend.finishWorkingStatus()
      if (cb) cb(null, data)
    })
  }

  function refineText(inputText, promptOverride, onSuccess, onError) {
    if (!root.backend.cliAvailable || !root.backend.cliPath) {
      if (onError) onError(root.backend.cliError || "typo CLI not found")
      return
    }
    if (qpRefineProc.running) {
      root._cancelled = true
      qpRefineProc.running = false
    }
    root._cancelled = false
    root._hadTerminalEvent = false
    root._successCb = onSuccess || null
    root._errorCb = onError || null
    root.backend.beginWorkingStatus("processing", true)

    var cmd = [root.backend.cliPath, "refine", "--input", String(inputText || ""), "--json", "--no-notify"]
    var p = String(promptOverride || "").trim()
    if (p.length > 0) {
      cmd.push("--prompt")
      cmd.push(p)
    }
    qpRefineProc.command = cmd
    qpRefineProc.running = true
  }

  function cancelRefineText() {
    root._cancelled = true
    root._successCb = null
    root._errorCb = null
    if (qpRefineProc.running) qpRefineProc.running = false
    root.backend.finishWorkingStatus()
  }

  function pasteText(text, windowId, copyAlso, cb) {
    if (!root.backend.cliAvailable || !root.backend.cliPath) {
      var missingMsg = root.backend.cliError || "typo CLI not found"
      root.backend.failRefine(missingMsg)
      if (cb) cb({ code: "cli_missing", message: missingMsg }, null)
      return
    }
    var args = ["paste", "--input", String(text || "")]
    var wid = String(windowId || "").trim()
    if (wid.length > 0) {
      args.push("--window")
      args.push(wid)
    }
    if (copyAlso) {
      args.push("--copy")
    }
    root.backend.runCli(args, function(err, data) {
      if (err) {
        root.backend.failRefine(err.message || "Paste failed")
      } else {
        root.backend.lastError = ""
        root.backend.setTransientStatus("success", 1500)
      }
      if (cb) cb(err, data)
    })
  }
}
