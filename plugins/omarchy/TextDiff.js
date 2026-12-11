.pragma library

// Token-level diff helper matching macOS TypoKit TextDiff (CJK per-char, Latin per-word).
var MAX_TOKENS = 1200

function isCjkCode(code) {
  return (code >= 0x3040 && code <= 0x30FF)
    || (code >= 0x3400 && code <= 0x4DBF)
    || (code >= 0x4E00 && code <= 0x9FFF)
    || (code >= 0xAC00 && code <= 0xD7AF)
    || (code >= 0xF900 && code <= 0xFAFF)
    || (code >= 0x3000 && code <= 0x303F)
    || (code >= 0xFF00 && code <= 0xFFEF)
}

function isWordChar(ch) {
  return /[A-Za-z0-9_']/.test(ch)
}

function isSpaceChar(ch) {
  return /\s/.test(ch)
}

function tokenize(text) {
  var s = String(text || "")
  var tokens = []
  var cur = ""
  var curClass = ""

  function flush() {
    if (cur.length > 0) {
      tokens.push(cur)
      cur = ""
      curClass = ""
    }
  }

  for (var i = 0; i < s.length; i++) {
    var ch = s.charAt(i)
    var code = s.charCodeAt(i)
    if (isCjkCode(code)) {
      flush()
      tokens.push(ch)
      continue
    }
    var cls = isSpaceChar(ch) ? "space" : (isWordChar(ch) ? "word" : "other")
    if (cls === "other") {
      flush()
      tokens.push(ch)
      continue
    }
    if (cls !== curClass) flush()
    cur += ch
    curClass = cls
  }
  flush()
  return tokens
}

function pushSeg(arr, kind, text) {
  if (arr.length > 0 && arr[arr.length - 1].kind === kind) {
    arr[arr.length - 1].text += text
  } else {
    arr.push({ kind: kind, text: text })
  }
}

function compare(original, refined) {
  var origStr = String(original || "")
  var refStr = String(refined || "")
  var a = tokenize(origStr)
  var b = tokenize(refStr)

  if (a.length > MAX_TOKENS || b.length > MAX_TOKENS) {
    return {
      original: [{ kind: "same", text: origStr }],
      refined: [{ kind: "same", text: refStr }]
    }
  }

  var n = a.length
  var m = b.length
  var cols = m + 1
  var dp = new Int32Array((n + 1) * cols)

  for (var i = n - 1; i >= 0; i--) {
    var row = i * cols
    var nextRow = (i + 1) * cols
    for (var j = m - 1; j >= 0; j--) {
      if (a[i] === b[j]) {
        dp[row + j] = dp[nextRow + j + 1] + 1
      } else {
        var down = dp[nextRow + j]
        var right = dp[row + j + 1]
        dp[row + j] = down >= right ? down : right
      }
    }
  }

  var left = []
  var right = []
  var pi = 0
  var pj = 0
  while (pi < n || pj < m) {
    if (pi < n && pj < m && a[pi] === b[pj]) {
      pushSeg(left, "same", a[pi])
      pushSeg(right, "same", b[pj])
      pi++
      pj++
    } else if (pj < m && (pi === n || dp[pi * cols + pj + 1] >= dp[(pi + 1) * cols + pj])) {
      var insKind = /^\s+$/.test(b[pj]) ? "same" : "inserted"
      pushSeg(right, insKind, b[pj])
      pj++
    } else {
      var remKind = /^\s+$/.test(a[pi]) ? "same" : "removed"
      pushSeg(left, remKind, a[pi])
      pi++
    }
  }

  return { original: left, refined: right }
}

function escapeHtml(text) {
  return String(text || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/\r?\n/g, "<br/>")
}

function renderHtml(segments, removedBg, removedFg, insertedBg) {
  var out = ""
  for (var i = 0; i < segments.length; i++) {
    var seg = segments[i]
    var safe = escapeHtml(seg.text)
    if (seg.kind === "removed") {
      out += '<span style="background-color:' + removedBg + ';color:' + removedFg + ';text-decoration:line-through;">' + safe + '</span>'
    } else if (seg.kind === "inserted") {
      out += '<span style="background-color:' + insertedBg + ';">' + safe + '</span>'
    } else {
      out += safe
    }
  }
  return out
}

function compareHtml(original, refined, removedBg, removedFg, insertedBg) {
  var diff = compare(original, refined)
  return {
    originalHtml: renderHtml(diff.original, removedBg, removedFg, insertedBg),
    refinedHtml: renderHtml(diff.refined, removedBg, removedFg, insertedBg)
  }
}
