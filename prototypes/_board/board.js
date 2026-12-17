// Canvas shell, from prototype-layout-board v1. Project code lives in screens.js / screens.css.
// Renders window.ROWS × window.VARIANTS as a grid on one infinite canvas.
// Mouse: drag to pan (Space + drag anywhere) · wheel to scroll · ⌘/Ctrl + wheel or pinch to zoom.
// Touch: one finger pans, two fingers pinch-zoom and pan, tap a pin for its note.
// Keys: ↑↓←→ / 1–9 jump to page · + / − zoom · F fit · 0 100% · N inline notes · T light/dark · ? help · Esc close help.
// Selectable text: column heads, row labels, `.code` and `.note` blocks; everything else pans.
// Any element with `data-note` is a focusable annotation pin: click or Tab to it to unfold its note beside it.
(function () {
  const MIN_ZOOM = 0.1
  const MAX_ZOOM = 3
  const TEXT_AREAS = '.col-head, .row-label, .cell-head, .code, .note, [data-note], .pin-pop'
  const IS_MAC = /Mac|iPhone|iPad/.test(navigator.userAgentData?.platform || navigator.platform)
  const MODE_KEY = `layout-board-mode:${location.pathname}`
  const VIEW_KEY = `layout-board-view:${location.pathname}`
  const INLINE_KEY = `layout-board-inline:${location.pathname}`

  // Inject the canvas shell DOM (toolbar, help, nav, toast, canvas) when index.html omits it.
  // Keeps per-board index.html thin while remaining compatible with legacy full-shell HTML files.
  if (!document.getElementById('canvas')) {
    const shell = document.createElement('template')
    shell.innerHTML = `
  <div class="toolbar" id="toolbar" aria-label="Canvas tools">
    <button class="icon" data-act="out" title="Zoom out (-)" aria-label="Zoom out">
      <svg viewBox="0 0 24 24"><path d="M5 12h14" /></svg>
    </button>
    <span class="zoom-label" id="zoom-label">100%</span>
    <button class="icon" data-act="in" title="Zoom in (+)" aria-label="Zoom in">
      <svg viewBox="0 0 24 24"><path d="M5 12h14" /><path d="M12 5v14" /></svg>
    </button>
    <span class="page-label" id="page-label" hidden></span>
    <i class="tb-sep"></i>
    <button class="icon" data-act="fit" title="Fit to screen (F)" aria-label="Fit to screen">
      <svg viewBox="0 0 24 24"><polyline points="4 14 10 14 10 20" /><polyline points="20 10 14 10 14 4" /><line x1="14" x2="21" y1="10" y2="3" /><line x1="3" x2="10" y1="21" y2="14" /></svg>
    </button>
    <button class="icon" data-act="actual" title="Actual size 100% (0)" aria-label="Actual size">
      <svg viewBox="0 0 24 24"><path d="M4 9l2.5-2V17" /><path d="M12 10h.01" /><path d="M12 14h.01" /><path d="M17.5 9 20 7v10" /></svg>
    </button>
    <i class="tb-sep"></i>
    <button class="icon" data-act="nav" id="nav-btn" title="Navigate pages & pins" aria-label="Navigate pages and pins" aria-expanded="false">
      <svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="10" /><polygon points="16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88 16.24 7.76" /></svg>
    </button>
    <button class="icon" data-act="inline" id="inline-btn" title="Notes: pins · click to show note text inline (N)" aria-label="Toggle inline notes" aria-pressed="false">
      <svg class="i-show" viewBox="0 0 24 24"><path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z" /><path d="M8 9h8" /><path d="M8 13h5" /></svg>
      <svg class="i-hide" viewBox="0 0 24 24"><path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z" /><path d="M8 9h8" /><path d="M8 13h5" /><path d="m2 2 20 20" /></svg>
    </button>
    <button class="icon" data-act="mode" id="mode-btn" data-mode="light">
      <svg class="i-sun" viewBox="0 0 24 24"><circle cx="12" cy="12" r="4" /><path d="M12 2v2" /><path d="M12 20v2" /><path d="m4.93 4.93 1.41 1.41" /><path d="m17.66 17.66 1.41 1.41" /><path d="M2 12h2" /><path d="M20 12h2" /><path d="m6.34 17.66-1.41 1.41" /><path d="m19.07 4.93-1.41 1.41" /></svg>
      <svg class="i-moon" viewBox="0 0 24 24"><path d="M12 3a6 6 0 0 0 9 9 9 9 0 1 1-9-9Z" /></svg>
    </button>
    <button class="icon" data-act="help" title="Help (?)" aria-label="Help">
      <svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="10" /><path d="M9.09 9a3 3 0 0 1 5.83 1c0 2-3 3-3 3" /><path d="M12 17h.01" /></svg>
    </button>
  </div>

  <div class="help" id="help" role="dialog" aria-label="Controls" hidden>
    <div class="help-touch">
      <h2><svg viewBox="0 0 24 24"><path d="M18 11V6a2 2 0 0 0-4 0v0" /><path d="M14 10V4a2 2 0 0 0-4 0v2" /><path d="M10 10.5V6a2 2 0 0 0-4 0v8" /><path d="M18 8a2 2 0 1 1 4 0v6a8 8 0 0 1-8 8h-2c-2.8 0-4.5-.86-5.99-2.34l-3.6-3.6a2 2 0 0 1 2.83-2.82L7 15" /></svg>Touch</h2>
      <dl>
        <dt><svg viewBox="0 0 24 24"><path d="M5 9l-3 3 3 3" /><path d="M9 5l3-3 3 3" /><path d="M15 19l-3 3-3-3" /><path d="M19 9l3 3-3 3" /><path d="M2 12h20" /><path d="M12 2v20" /></svg>Drag</dt><dd>Pan</dd>
        <dt><svg viewBox="0 0 24 24"><circle cx="11" cy="11" r="8" /><path d="m21 21-4.3-4.3" /><path d="M11 8v6" /><path d="M8 11h6" /></svg>Pinch</dt><dd>Zoom</dd>
        <dt><svg viewBox="0 0 24 24"><path d="M14 4.1 12 6" /><path d="m5.1 8-2.9-.8" /><path d="m6 12-1.9 2" /><path d="M7.2 2.2 8 5.1" /><path d="M9.04 9.69a.5.5 0 0 1 .65-.65l11 4.5a.5.5 0 0 1-.07.95l-4.35 1.04a1 1 0 0 0-.74.74l-1.04 4.35a.5.5 0 0 1-.95.07z" /></svg>Tap a numbered pin</dt><dd>Show note · click again to copy</dd>
        <dt><svg viewBox="0 0 24 24"><circle cx="12" cy="12" r="10" /><polygon points="16.24 7.76 14.12 14.12 7.76 16.24 9.88 9.88 16.24 7.76" /></svg>Nav button</dt><dd>Jump between pages &amp; pins</dd>
        <dt><svg viewBox="0 0 24 24"><path d="M21 15a2 2 0 0 1-2 2H7l-4 4V5a2 2 0 0 1 2-2h14a2 2 0 0 1 2 2z" /><path d="M8 9h8" /><path d="M8 13h5" /></svg>Notes button</dt><dd>Notes: pins / inline text</dd>
        <dt><svg viewBox="0 0 24 24"><path d="M14 4.1 12 6" /><path d="m5.1 8-2.9-.8" /><path d="m6 12-1.9 2" /><path d="M7.2 2.2 8 5.1" /><path d="M9.04 9.69a.5.5 0 0 1 .65-.65l11 4.5a.5.5 0 0 1-.07.95l-4.35 1.04a1 1 0 0 0-.74.74l-1.04 4.35a.5.5 0 0 1-.95.07z" /></svg>Tap empty canvas</dt><dd>Close</dd>
      </dl>
    </div>
    <div class="help-desk">
      <h2><svg viewBox="0 0 24 24"><rect x="5" y="2" width="14" height="20" rx="7" /><path d="M12 6v4" /></svg>Mouse</h2>
      <dl>
        <dt><svg viewBox="0 0 24 24"><path d="M5 9l-3 3 3 3" /><path d="M9 5l3-3 3 3" /><path d="M15 19l-3 3-3-3" /><path d="M19 9l3 3-3 3" /><path d="M2 12h20" /><path d="M12 2v20" /></svg>Drag</dt><dd>Pan</dd>
        <dt><svg viewBox="0 0 24 24"><path d="M18 11V6a2 2 0 0 0-4 0" /><path d="M14 10V4a2 2 0 0 0-4 0v2" /><path d="M10 10.5V6a2 2 0 0 0-4 0v8" /><path d="M18 8a2 2 0 1 1 4 0v6a8 8 0 0 1-8 8h-2c-2.8 0-4.5-.86-5.99-2.34l-3.6-3.6a2 2 0 0 1 2.83-2.82L7 15" /></svg><kbd>Space</kbd> + drag</dt><dd>Pan anywhere</dd>
        <dt><svg viewBox="0 0 24 24"><path d="m7 15 5 5 5-5" /><path d="m7 9 5-5 5 5" /></svg>Wheel</dt><dd>Scroll</dd>
        <dt><svg viewBox="0 0 24 24"><circle cx="11" cy="11" r="8" /><path d="m21 21-4.3-4.3" /><path d="M11 8v6" /><path d="M8 11h6" /></svg><kbd data-mod>⌘</kbd> + wheel · pinch</dt><dd>Zoom</dd>
        <dt><svg viewBox="0 0 24 24"><path d="M17 22h-1a4 4 0 0 1-4-4V6a4 4 0 0 1 4-4h1" /><path d="M7 22h1a4 4 0 0 0 4-4v-1" /><path d="M7 2h1a4 4 0 0 1 4 4v1" /></svg>Drag on text</dt><dd>Select (headings, notes, code)</dd>
        <dt><svg viewBox="0 0 24 24"><path d="M14 4.1 12 6" /><path d="m5.1 8-2.9-.8" /><path d="m6 12-1.9 2" /><path d="M7.2 2.2 8 5.1" /><path d="M9.04 9.69a.5.5 0 0 1 .65-.65l11 4.5a.5.5 0 0 1-.07.95l-4.35 1.04a1 1 0 0 0-.74.74l-1.04 4.35a.5.5 0 0 1-.95.07z" /></svg>Click a numbered pin</dt><dd>Show note · click again to copy</dd>
      </dl>
      <h2><svg viewBox="0 0 24 24"><rect x="2" y="4" width="20" height="16" rx="2" /><path d="M6 8h.01" /><path d="M10 8h.01" /><path d="M14 8h.01" /><path d="M18 8h.01" /><path d="M8 12h.01" /><path d="M12 12h.01" /><path d="M16 12h.01" /><path d="M7 16h10" /></svg>Keys</h2>
      <dl>
        <dt><kbd>↑</kbd><kbd>↓</kbd> <kbd>←</kbd><kbd>→</kbd></dt><dd>Jump between pages</dd>
        <dt><kbd>1</kbd>–<kbd>9</kbd></dt><dd>Go to page # (e.g. 10)</dd>
        <dt><kbd>+</kbd> <kbd>-</kbd></dt><dd>Zoom in / out</dd>
        <dt><kbd>F</kbd></dt><dd>Fit to screen</dd>
        <dt><kbd>0</kbd></dt><dd>Actual size (100%)</dd>
        <dt><kbd>N</kbd></dt><dd>Notes: pins / inline text</dd>
        <dt><kbd>T</kbd></dt><dd>Light / dark</dd>
        <dt><kbd>?</kbd></dt><dd>Show this help</dd>
        <dt><kbd>Tab</kbd> <kbd>[</kbd> <kbd>]</kbd></dt><dd>Next / prev pin (current page)</dd>
        <dt><kbd>Esc</kbd></dt><dd>Close / clear page focus</dd>
      </dl>
    </div>
  </div>

  <div class="nav-pages" id="nav-pages" role="menu" aria-label="Pages" hidden></div>

  <div class="nav-bar" id="nav-bar" role="region" aria-label="Page and pin navigation" hidden>
    <div class="nav-variants" id="nav-variants" hidden></div>
    <div class="nav-row">
      <button class="icon" data-nav="prev-page" aria-label="Previous page">
        <svg viewBox="0 0 24 24"><path d="m15 18-6-6 6-6" /></svg>
      </button>
      <button class="nav-cur" id="nav-page-btn" data-nav="pages" aria-expanded="false">—</button>
      <button class="icon" data-nav="next-page" aria-label="Next page">
        <svg viewBox="0 0 24 24"><path d="m9 18 6-6-6-6" /></svg>
      </button>
      <i class="tb-sep"></i>
      <button class="icon" data-nav="prev-pin" aria-label="Previous pin">
        <svg viewBox="0 0 24 24"><path d="m15 18-6-6 6-6" /></svg>
      </button>
      <span class="nav-pin-label" id="nav-pin-label">#</span>
      <button class="icon" data-nav="next-pin" aria-label="Next pin">
        <svg viewBox="0 0 24 24"><path d="m9 18 6-6-6-6" /></svg>
      </button>
    </div>
  </div>

  <div class="toast" id="toast" role="status" aria-live="polite" hidden></div>

  <main class="canvas" id="canvas">
    <div class="board" id="board"></div>
  </main>`
    const firstScript = document.body.querySelector('script')
    document.body.insertBefore(shell.content, firstScript)
  }

  const canvasEl = document.getElementById('canvas')
  const boardEl = document.getElementById('board')
  const toolbarEl = document.getElementById('toolbar')
  const zoomLabelEl = document.getElementById('zoom-label')
  const modeBtnEl = document.getElementById('mode-btn')
  const helpEl = document.getElementById('help')
  const view = { x: 0, y: 0, z: 1 }

  let notePin = null

  // ---------- built-in device frames ----------
  // Opt-in presets usable via `VARIANTS[].frame` (auto-wraps every cell + supplies default meta)
  // or directly via `BOARD.frame(preset, innerHtml, opts)` for per-screen options (title, url, cls, chrome: false).
  const FRAMES = {
    phone: { meta: 'Phone · 393×852 pt' },
    tablet: { meta: 'Tablet · 820×1180 pt' },
    'tablet-landscape': { meta: 'Tablet · 1180×820 pt' },
    watch: { meta: 'Watch · 198×242 pt' },
    desktop: { meta: 'Desktop · 1280×800' },
    browser: { meta: 'Web · 1440×900' },
  }

  function renderFrame(preset, innerHtml, opts = {}) {
    if (!FRAMES[preset])
      return innerHtml
    const cls = opts.cls ? ` ${opts.cls}` : ''
    const showChrome = opts.chrome !== false
    if (preset === 'phone' || preset === 'tablet' || preset === 'tablet-landscape') {
      const isPhone = preset === 'phone'
      const status = showChrome
        ? `<div class="bf-status"><span>9:41</span>${isPhone ? '<span class="bf-island"></span>' : '<span></span>'}<span>5G · 100%</span></div>`
        : ''
      const home = showChrome ? '<div class="bf-home"></div>' : ''
      return `<div class="bf bf-${preset}${cls}" data-bf="${preset}"><div class="bf-screen">${status}<div class="bf-body">${innerHtml}</div>${home}</div></div>`
    }
    if (preset === 'watch') {
      const status = showChrome
        ? '<div class="bf-watch-status" aria-hidden="true"><span>9:41</span></div>'
        : ''
      return `<div class="bf bf-watch${cls}" data-bf="watch"><span class="bf-crown" aria-hidden="true"></span><div class="bf-screen">${status}<div class="bf-body">${innerHtml}</div></div></div>`
    }
    const dots = '<span class="bf-dots" aria-hidden="true"><i></i><i></i><i></i></span>'
    const bar = preset === 'browser'
      ? `<div class="bf-titlebar">${dots}<span class="bf-url">${escapeAttr(opts.url || 'example.com')}</span><span class="bf-bar-pad"></span></div>`
      : `<div class="bf-titlebar">${dots}<span class="bf-wtitle">${escapeAttr(opts.title || '')}</span><span class="bf-bar-pad"></span></div>`
    return `<div class="bf bf-${preset}${cls}" data-bf="${preset}">${showChrome ? bar : ''}<div class="bf-body">${innerHtml}</div></div>`
  }

  window.BOARD = { frame: renderFrame, FRAMES }

  // ---------- board ----------
  // ROWS: [{ id?, no, title, group?, notes: [], states?: [{ id, label, notes?: [] }] }]
  // VARIANTS: [{ name, concept, traits: [], cls?, frame?, meta?, screens: { [id]: () => html } }]
  // `cls` is added to the variant's column head and cells, so screens.css can theme a whole column.
  // `frame` (optional) auto-wraps cells in a built-in device preset and supplies a default `meta`.
  // `meta` (optional) is shown beside the cell ID above each frame (e.g. device model & viewport size).
  // Cell IDs follow [Column A-Z][Row 01-99][State a-z] (omitting single-column or single-state layers).
  function colLetter(idx) {
    return String.fromCharCode(65 + idx)
  }

  function stateLetter(idx) {
    return String.fromCharCode(97 + idx)
  }

  function escapeAttr(str) {
    return String(str)
      .replace(/&/g, '&amp;')
      .replace(/"/g, '&quot;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
  }

  function cellMeta(v, totalCols) {
    if (v.meta)
      return String(v.meta)
    if (v.frame && FRAMES[v.frame])
      return FRAMES[v.frame].meta
    return totalCols > 1 ? String(v.name || '').split('·')[0].trim() : ''
  }

  function renderBoard() {
    const variants = window.VARIANTS
    const singleColWithStates = variants.length === 1 && window.ROWS.some(r => Array.isArray(r.states) && r.states.length > 0)
    boardEl.style.gridTemplateColumns = `240px repeat(${variants.length}, max-content)`

    const head = `<div></div>${variants.map((v, c) => {
      const keyBadge = variants.length > 1 ? `<span class="col-key">${colLetter(c)}</span>` : ''
      const metaPill = singleColWithStates && v.meta ? `<span class="col-meta">${v.meta}</span>` : ''
      return `
      <div class="col-head ${v.cls || ''}">
        <div class="col-title">${keyBadge}<strong>${v.name}</strong>${metaPill}</div>
        <p>${v.concept}</p>
        <ul>${(v.traits || []).map(t => `<li>${t}</li>`).join('')}</ul>
      </div>`
    }).join('')}`

    let prevGroup = null
    const rows = window.ROWS.map((r, rIdx) => {
      const groupHtml = r.group && r.group !== prevGroup
        ? `<div class="group-head"><span>${r.group}</span></div>`
        : ''
      if (r.group)
        prevGroup = r.group

      const labelHtml = `
      <div class="row-label">
        <span class="row-no">${r.no}</span>
        <strong>${r.title}</strong>
        <ul>${(r.notes || []).map(n => `<li>${n}</li>`).join('')}</ul>
      </div>`

      const states = r.states?.length ? r.states : [{ id: r.id, label: '' }]
      let flatCol = 0

      const colsHtml = variants.map((v, vIdx) => {
        const colPrefix = variants.length > 1 ? colLetter(vIdx) : ''
        const vMeta = cellMeta(v, variants.length)

        const cellsHtml = states.map((s, sIdx) => {
          const raw = v.screens[s.id]?.() ?? ''
          const html = raw.trim() && v.frame && FRAMES[v.frame] && !raw.includes('data-bf=')
            ? renderFrame(v.frame, raw)
            : raw
          const stateSuffix = r.states?.length ? stateLetter(sIdx) : ''
          const id = `${colPrefix}${r.no ?? ''}${stateSuffix}`
          const meta = s.label
            ? (variants.length > 1 && vMeta ? `${s.label} · ${vMeta}` : s.label)
            : vMeta
          const title = s.label && vMeta ? `${s.label} · ${vMeta}` : (meta || vMeta || '')
          const metaHtml = meta
            ? `<span class="cell-meta" title="${escapeAttr(title)}">${meta}</span>`
            : ''
          const badge = html.trim()
            ? `<div class="cell-head"><span class="cell-id" title="Click to copy · drag to select">${id}</span>${metaHtml}</div>`
            : ''
          const stateNotes = s.notes?.length
            ? `<ul class="note state-notes">${s.notes.map(n => `<li>${n}</li>`).join('')}</ul>`
            : ''
          const c = flatCol++
          return `<div class="cell ${v.cls || ''}" data-row="${rIdx}" data-col="${c}" data-variant="${vIdx}">${badge}${html}${stateNotes}</div>`
        }).join('')

        return `<div class="cell-group${states.length > 1 ? ' multi' : ''}">${cellsHtml}</div>`
      }).join('')

      return groupHtml + labelHtml + colsHtml
    }).join('')

    boardEl.innerHTML = head + rows
    boardEl.querySelectorAll('[data-note]').forEach((el) => {
      el.tabIndex = 0
      el.setAttribute('role', 'button')
      el.setAttribute('aria-label', `${el.textContent.trim()} ${el.dataset.note}`)
    })
    liftPins()
  }

  // Lift collapsed pins out of device frames (.bf-body / .bf-screen have overflow:hidden
  // and rounded bezels that would otherwise clip edge-placed pins) into their host .cell.
  function liftPins() {
    boardEl.querySelectorAll('.bf [data-note]').forEach((pin) => {
      const host = pin.closest('.cell')
      if (!host)
        return
      const hr = host.getBoundingClientRect()
      const pr = pin.getBoundingClientRect()
      const scale = hr.width / host.offsetWidth || 1
      const left = (pr.left - hr.left) / scale
      const top = (pr.top - hr.top) / scale
      pin.style.left = `${left}px`
      pin.style.top = `${top}px`
      pin.style.right = 'auto'
      pin.style.bottom = 'auto'
      host.appendChild(pin)
    })
  }

  // ---------- annotation pins ----------
  // Render the active unfolded pin as a single-line overlay in #board so it is never wrapped
  // or clipped by a frame's overflow:hidden and can extend freely past the device edge.
  let pinPopEl = null

  function dismissPinPop(el) {
    if (!el)
      return
    el.classList.remove('open')
    const cleanup = () => el.remove()
    el.addEventListener('transitionend', (e) => {
      if (e.propertyName === 'max-width')
        cleanup()
    })
    setTimeout(cleanup, 260)
  }

  function createPinPop(pin, immediate = false) {
    const host = pin.closest('.cell') || boardEl
    const hr = host.getBoundingClientRect()
    const pr = pin.getBoundingClientRect()
    const scale = hr.width / host.offsetWidth || view.z
    const rev = getComputedStyle(pin).flexDirection === 'row-reverse'
    const top = (pr.top - hr.top) / scale
    const h = pr.height / scale
    const el = document.createElement('div')
    el.className = `pin-pop${rev ? ' rev' : ''}${immediate ? ' open' : ''}`
    el.dataset.note = pin.dataset.note || ''
    el.style.top = `${top}px`
    el.style.height = `${h}px`
    if (rev) {
      el.style.right = `${host.offsetWidth - (pr.right - hr.left) / scale}px`
    }
    else {
      el.style.left = `${(pr.left - hr.left) / scale}px`
    }
    const no = document.createElement('span')
    no.className = 'pin-pop-no'
    no.style.minWidth = `${h}px`
    no.style.height = `${h}px`
    no.textContent = pin.textContent.trim()
    const txt = document.createElement('span')
    txt.className = 'pin-pop-txt'
    txt.textContent = pin.dataset.note || ''
    el.append(no, txt)
    host.appendChild(el)
    if (!immediate) {
      // Paint collapsed state first, then smoothly expand on next animation frame.
      void el.offsetWidth
      requestAnimationFrame(() => el.classList.add('open'))
    }
    return el
  }

  function mountPinPop(pin) {
    dismissPinPop(pinPopEl)
    pinPopEl = createPinPop(pin, false)
  }

  function syncInlinePops(on, animate = true) {
    boardEl.querySelectorAll('.pin-pop.inline-pop').forEach(el => (animate ? dismissPinPop(el) : el.remove()))
    if (!on)
      return
    boardEl.querySelectorAll('[data-note]').forEach((pin) => {
      if (pin.classList.contains('pin-pop'))
        return
      const el = createPinPop(pin, !animate)
      el.classList.add('inline-pop')
    })
  }

  function showNote(pin) {
    if (notePin === pin)
      return
    notePin?.classList.remove('on')
    notePin = pin
    pin.classList.add('on')
    if (!document.body.classList.contains('inline-notes'))
      mountPinPop(pin)
    updateNavUI()
  }

  function hideNote() {
    notePin?.classList.remove('on')
    notePin = null
    dismissPinPop(pinPopEl)
    pinPopEl = null
    updateNavUI()
  }

  async function copyNote(text) {
    try {
      await navigator.clipboard.writeText(text)
    }
    catch {
      const ta = document.createElement('textarea')
      ta.value = text
      ta.style.cssText = 'position:fixed;opacity:0'
      document.body.appendChild(ta)
      ta.select()
      document.execCommand('copy')
      ta.remove()
    }
    toast('Copied')
  }

  // Cycle pins within the current page only, with a closed state after the last pin (1 -> 2 -> closed -> 1).
  let pinScope = null

  function stepPin(dir) {
    const scope = (page && cellAt(page.r, page.c))
      || notePin?.closest('.cell')
      || pinScope
      || boardEl.querySelector('.cell:has([data-note])')
    if (!scope)
      return
    pinScope = scope
    const pins = [...scope.querySelectorAll('[data-note]')]
    if (!pins.length)
      return
    const cur = notePin ? pins.indexOf(notePin) : -1
    const next = cur === -1 ? (dir > 0 ? 0 : pins.length - 1) : cur + dir
    if (next < 0 || next >= pins.length) {
      notePin?.blur()
      return hideNote()
    }
    const pin = pins[next]
    showNote(pin)
    pin.focus({ preventScroll: true })
    const r = pin.getBoundingClientRect()
    const inView = r.left >= 64 && r.right <= canvasEl.clientWidth - 64
      && r.top >= 64 && r.bottom <= canvasEl.clientHeight - 88
    if (!inView) {
      const br = boardEl.getBoundingClientRect()
      const px = (r.left + r.width / 2 - br.left) / view.z
      const py = (r.top + r.height / 2 - br.top) / view.z
      view.x = canvasEl.clientWidth / 2 - px * view.z
      view.y = canvasEl.clientHeight / 2 - py * view.z
      boardEl.classList.add('animating')
      clearTimeout(animTimer)
      animTimer = setTimeout(() => boardEl.classList.remove('animating'), 360)
      apply()
    }
  }

  function isPinBadge(pin, e) {
    if (pin.firstElementChild)
      return pin.firstElementChild.contains(e.target)
    const r = pin.getBoundingClientRect()
    const rev = getComputedStyle(pin).flexDirection === 'row-reverse'
    return rev ? e.clientX >= r.right - r.height : e.clientX <= r.left + r.height
  }

  // Collapsed pin: click unfolds it.
  // Unfolded pin: click the number badge to collapse it; click the note text (or any pin in inline mode) to copy.
  let pinDown = null
  boardEl.addEventListener('pointerdown', (e) => {
    const pin = e.target.closest?.('[data-note]')
    pinDown = pin ? { pin, open: pin.classList.contains('on') } : null
  })
  boardEl.addEventListener('focusin', (e) => {
    const pin = e.target.closest?.('[data-note]')
    if (pin && !document.body.classList.contains('inline-notes'))
      showNote(pin)
  })
  boardEl.addEventListener('click', (e) => {
    const cellIdEl = e.target.closest?.('.cell-id')
    if (cellIdEl) {
      if (window.getSelection()?.isCollapsed !== false)
        copyNote(cellIdEl.textContent.trim())
      return
    }
    const pop = e.target.closest?.('.pin-pop')
    if (pop) {
      if (pop.classList.contains('inline-pop'))
        return copyNote(pop.dataset.note)
      if (notePin) {
        if (e.target.closest?.('.pin-pop-no')) {
          notePin.blur()
          return hideNote()
        }
        return copyNote(notePin.dataset.note)
      }
    }
    const pin = e.target.closest?.('[data-note]')
    const down = pinDown
    pinDown = null
    if (!pin)
      return
    if (document.body.classList.contains('inline-notes'))
      return copyNote(pin.dataset.note)
    if (down?.pin === pin && down.open) {
      if (isPinBadge(pin, e)) {
        pin.blur()
        return hideNote()
      }
      return copyNote(pin.dataset.note)
    }
    showNote(pin)
  })
  // Close when focus or a press lands outside any pin or active popup.
  document.addEventListener('focusout', (e) => {
    const next = e.relatedTarget
    if (notePin && !next?.closest?.('[data-note], .pin-pop'))
      hideNote()
  })
  document.addEventListener('pointerdown', (e) => {
    if (notePin && !e.target.closest?.('[data-note], .pin-pop'))
      hideNote()
  })

  // ---------- view ----------
  // Zoom, pan and the current page survive a reload (per board, in localStorage).
  let saveTimer = 0

  function flushView() {
    clearTimeout(saveTimer)
    localStorage.setItem(VIEW_KEY, JSON.stringify({ x: view.x, y: view.y, z: view.z, page }))
  }

  function saveView() {
    clearTimeout(saveTimer)
    saveTimer = setTimeout(flushView, 150)
  }
  window.addEventListener('pagehide', flushView)

  function restoreView() {
    try {
      const v = JSON.parse(localStorage.getItem(VIEW_KEY))
      if (![v?.x, v?.y, v?.z].every(Number.isFinite))
        return false
      Object.assign(view, { x: v.x, y: v.y, z: Math.max(MIN_ZOOM, Math.min(MAX_ZOOM, v.z)) })
      page = v.page && cellAt(v.page.r, v.page.c) ? v.page : null
      markPage(page && cellAt(page.r, page.c))
      showPageLabel()
      apply()
      return true
    }
    catch {
      return false
    }
  }

  function apply() {
    boardEl.style.transform = `translate(${view.x}px, ${view.y}px) scale(${view.z})`
    zoomLabelEl.textContent = `${Math.round(view.z * 100)}%`
    saveView()
  }

  function fit() {
    const pad = 40
    const w = boardEl.offsetWidth
    const h = boardEl.offsetHeight
    const z = Math.min((canvasEl.clientWidth - pad * 2) / w, (canvasEl.clientHeight - pad * 2) / h)
    view.z = Math.max(MIN_ZOOM, Math.min(1, z))
    view.x = (canvasEl.clientWidth - w * view.z) / 2
    view.y = (canvasEl.clientHeight - h * view.z) / 2
    page = null
    markPage(null)
    showPageLabel()
    boardEl.classList.add('animating')
    clearTimeout(animTimer)
    animTimer = setTimeout(() => boardEl.classList.remove('animating'), 360)
    apply()
  }

  // ---------- page navigation ----------
  // Arrow keys jump between pages: ↑/↓ rows, ←/→ variant columns. The target cell is fitted and animated.
  let page = null
  const pageLabelEl = document.getElementById('page-label')
  let animTimer = 0

  function cellAt(r, c) {
    return boardEl.querySelector(`.cell[data-row="${r}"][data-col="${c}"]`)
  }

  function rowColCount(r) {
    return boardEl.querySelectorAll(`.cell[data-row="${r}"]`).length
  }

  // Target the page frame inside a cell, excluding `.cell-head` above and any sibling `.note` list below it.
  function pageTarget(cell) {
    if (!cell)
      return null
    const content = [...cell.children].find(el => !el.classList.contains('cell-head') && !el.classList.contains('note'))
    if (!content)
      return cell
    const wrap = content.querySelector(':scope > .note') ? content : null
    return wrap?.querySelector(':scope > :not(.note)') || content
  }

  function selectPage(r, c) {
    const rows = window.ROWS.length
    const nr = Math.max(0, Math.min(rows - 1, r))
    const cols = Math.max(1, rowColCount(nr))
    page = { r: nr, c: Math.max(0, Math.min(cols - 1, c)) }
    const cell = cellAt(page.r, page.c)
    if (!cell)
      return
    pinScope = cell
    markPage(cell)
    showPageLabel()
    saveView()
  }

  function clearPage() {
    if (!page)
      return
    page = null
    markPage(null)
    showPageLabel()
    saveView()
  }

  function gotoPage(r, c, zoom = null) {
    const rows = window.ROWS.length
    const nr = Math.max(0, Math.min(rows - 1, r))
    const cols = Math.max(1, rowColCount(nr))
    page = { r: nr, c: Math.max(0, Math.min(cols - 1, c)) }
    const cell = cellAt(page.r, page.c)
    const target = pageTarget(cell)
    if (!target)
      return
    pinScope = cell
    markPage(cell)
    const br = boardEl.getBoundingClientRect()
    const tr = target.getBoundingClientRect()
    const curScale = br.width / boardEl.offsetWidth || view.z
    const tx = (tr.left - br.left) / curScale
    const ty = (tr.top - br.top) / curScale
    const tw = tr.width / curScale
    const th = tr.height / curScale
    if (zoom !== null)
      view.z = Math.max(MIN_ZOOM, Math.min(MAX_ZOOM, zoom))
    view.x = (canvasEl.clientWidth - tw * view.z) / 2 - tx * view.z
    view.y = (canvasEl.clientHeight - th * view.z) / 2 - ty * view.z
    boardEl.classList.add('animating')
    clearTimeout(animTimer)
    animTimer = setTimeout(() => boardEl.classList.remove('animating'), 360)
    apply()
    showPageLabel()
  }

  // Highlight the current page frame with a border (excluding notes below); Esc or fit() clears it.
  function markPage(cell) {
    boardEl.querySelector('.page-on')?.classList.remove('page-on')
    pageTarget(cell)?.classList.add('page-on')
  }

  // Digit chord jump: 1-9 jumps to that page number; waits briefly only when a longer multi-digit page exists (e.g. 10, 20).
  let pageBuf = ''
  let pageBufTimer = 0

  function pageNumbers() {
    return window.ROWS.map((r, i) => {
      const n = Number.parseInt(r.no, 10)
      return Number.isFinite(n) ? n : i + 1
    })
  }

  function clearPageBuf() {
    clearTimeout(pageBufTimer)
    pageBuf = ''
  }

  function commitPageBuf() {
    const buf = pageBuf
    clearPageBuf()
    if (!buf)
      return
    const n = Number.parseInt(buf, 10)
    const idx = pageNumbers().indexOf(n)
    if (idx !== -1) {
      toastEl.hidden = true
      gotoPage(idx, page?.c ?? 0)
    }
    else {
      toast(`No page ${n}`)
    }
  }

  function pushPageDigit(d) {
    pageBuf += d
    clearTimeout(pageBufTimer)
    const hasLonger = pageNumbers().some((n) => {
      const s = String(n)
      return s.startsWith(pageBuf) && s.length > pageBuf.length
    })
    if (!hasLonger) {
      commitPageBuf()
    }
    else {
      toast(`Go to page ${pageBuf}…`)
      pageBufTimer = setTimeout(commitPageBuf, 400)
    }
  }

  function showPageLabel() {
    pageLabelEl.hidden = !page
    if (!page) {
      updateNavUI()
      return
    }
    const row = window.ROWS[page.r]
    const total = String(window.ROWS.length).padStart(2, '0')
    const id = cellAt(page.r, page.c)?.querySelector('.cell-id')?.textContent.trim() || row.no
    pageLabelEl.textContent = `${id} · ${row.no}/${total}`
    pageLabelEl.title = row.title
    updateNavUI()
  }

  function step(dr, dc) {
    if (!page)
      return gotoPage(0, 0)
    gotoPage(page.r + dr, page.c + dc)
  }

  function zoomAt(clientX, clientY, factor) {
    const rect = canvasEl.getBoundingClientRect()
    const px = clientX - rect.left
    const py = clientY - rect.top
    const z = Math.max(MIN_ZOOM, Math.min(MAX_ZOOM, view.z * factor))
    view.x = px - ((px - view.x) * z) / view.z
    view.y = py - ((py - view.y) * z) / view.z
    view.z = z
    apply()
  }

  function zoomCenter(factor) {
    const rect = canvasEl.getBoundingClientRect()
    zoomAt(rect.left + rect.width / 2, rect.top + rect.height / 2, factor)
  }

  canvasEl.addEventListener('wheel', (e) => {
    e.preventDefault()
    if (e.ctrlKey || e.metaKey) {
      // Trackpad pinch arrives as ctrl + wheel with small deltas; clamp each event to ±8%.
      const step = Math.max(-0.08, Math.min(0.08, -e.deltaY * 0.002))
      zoomAt(e.clientX, e.clientY, 1 + step)
    }
    else {
      view.x -= e.deltaX
      view.y -= e.deltaY
      apply()
    }
  }, { passive: false })

  // ---------- pan + pinch ----------
  // Mouse: pans unless the press starts on selectable text (Space or middle button pans anywhere).
  // Touch / pen: one finger pans anywhere, two fingers pinch-zoom around their midpoint and pan.
  // A touch only starts panning after it moves a few px, so taps still reach pins and text.
  const TAP_SLOP = 6
  const pointers = new Map()
  let gesture = null
  let tap = null
  let spaceHeld = false

  const pointerList = () => [...pointers.values()]

  function startGesture() {
    const list = pointerList()
    if (list.length >= 2) {
      const [a, b] = list
      const rect = canvasEl.getBoundingClientRect()
      gesture = {
        type: 'pinch',
        dist: Math.hypot(a.x - b.x, a.y - b.y) || 1,
        cx: (a.x + b.x) / 2 - rect.left,
        cy: (a.y + b.y) / 2 - rect.top,
        v: { ...view },
      }
      list.forEach(p => capture(p.id))
    }
    else if (list.length === 1) {
      const p = list[0]
      gesture = { type: 'pan', x: p.x, y: p.y, v: { ...view }, started: false }
    }
    else {
      gesture = null
    }
  }

  function capture(id) {
    try {
      canvasEl.setPointerCapture(id)
    }
    catch {}
    canvasEl.classList.add('dragging')
  }

  canvasEl.addEventListener('pointerdown', (e) => {
    const mouse = e.pointerType === 'mouse'
    if (mouse) {
      const pan = e.button === 1 || (e.button === 0 && (spaceHeld || !e.target.closest?.(TEXT_AREAS)))
      if (!pan)
        return
      e.preventDefault()
      window.getSelection()?.removeAllRanges()
    }
    else if (pointers.size >= 2) {
      return
    }
    pointers.set(e.pointerId, { id: e.pointerId, x: e.clientX, y: e.clientY, mouse })
    if (pointers.size === 1 && (!mouse || (e.button === 0 && !spaceHeld))) {
      tap = { id: e.pointerId, x: e.clientX, y: e.clientY, target: e.target, moved: false, hadNote: !!notePin }
    }
    else {
      tap = null
    }
    startGesture()
  })

  canvasEl.addEventListener('pointermove', (e) => {
    const p = pointers.get(e.pointerId)
    if (!p || !gesture)
      return
    p.x = e.clientX
    p.y = e.clientY
    if (tap && tap.id === e.pointerId && Math.hypot(p.x - tap.x, p.y - tap.y) >= TAP_SLOP)
      tap.moved = true
    if (gesture.type === 'pan') {
      const dx = p.x - gesture.x
      const dy = p.y - gesture.y
      if (!gesture.started) {
        if (Math.hypot(dx, dy) < TAP_SLOP)
          return
        gesture.started = true
        window.getSelection()?.removeAllRanges()
        capture(p.id)
      }
      view.x = gesture.v.x + dx
      view.y = gesture.v.y + dy
    }
    else {
      const [a, b] = pointerList()
      const rect = canvasEl.getBoundingClientRect()
      const z = Math.max(MIN_ZOOM, Math.min(MAX_ZOOM, gesture.v.z * (Math.hypot(a.x - b.x, a.y - b.y) / gesture.dist)))
      const cx = (a.x + b.x) / 2 - rect.left
      const cy = (a.y + b.y) / 2 - rect.top
      // Keep the canvas point that started under the fingers' midpoint under the midpoint now.
      view.x = cx - ((gesture.cx - gesture.v.x) * z) / gesture.v.z
      view.y = cy - ((gesture.cy - gesture.v.y) * z) / gesture.v.z
      view.z = z
    }
    apply()
  })

  const endDrag = (e) => {
    if (!pointers.delete(e.pointerId))
      return
    if (!pointers.size)
      canvasEl.classList.remove('dragging')
    if (e.type === 'pointerup' && tap && tap.id === e.pointerId && !tap.moved) {
      const cell = tap.target.closest?.('.cell')
      if (cell && !tap.target.closest?.(TEXT_AREAS)) {
        selectPage(Number(cell.dataset.row), Number(cell.dataset.col))
      }
      else if (!cell && !tap.hadNote && !tap.target.closest?.('.col-head, .row-label')) {
        clearPage()
      }
    }
    if (tap?.id === e.pointerId)
      tap = null
    startGesture()
  }
  canvasEl.addEventListener('pointerup', endDrag)
  canvasEl.addEventListener('pointercancel', endDrag)

  boardEl.addEventListener('dblclick', (e) => {
    const cell = e.target.closest?.('.cell')
    if (!cell || e.target.closest?.(TEXT_AREAS))
      return
    gotoPage(Number(cell.dataset.row), Number(cell.dataset.col), 1)
  })

  // Rotating the phone or resizing the window changes the canvas size: re-fit.
  let lastSize = `${innerWidth}x${innerHeight}`
  window.addEventListener('resize', () => {
    const size = `${innerWidth}x${innerHeight}`
    // Ignore height-only changes (mobile URL bar showing / hiding) so the view does not jump.
    if (size === lastSize || innerWidth === Number(lastSize.split('x')[0]))
      return
    lastSize = size
    fit()
  })

  // ---------- light / dark ----------
  // `?mode=` wins, then the last choice for this board, then light.
  let mode = 'light'

  function setMode(next) {
    mode = next === 'dark' ? 'dark' : 'light'
    document.body.classList.toggle('light', mode === 'light')
    modeBtnEl.dataset.mode = mode
    modeBtnEl.title = `Switch to ${mode === 'light' ? 'dark' : 'light'} (T)`
    modeBtnEl.setAttribute('aria-label', modeBtnEl.title)
    localStorage.setItem(MODE_KEY, mode)
    const url = new URL(location.href)
    url.searchParams.set('mode', mode)
    history.replaceState(null, '', url)
  }

  const toggleMode = () => setMode(mode === 'dark' ? 'light' : 'dark')

  // ---------- toast ----------
  const toastEl = document.getElementById('toast')
  let toastTimer = 0

  function toast(text) {
    toastEl.textContent = text
    toastEl.hidden = false
    clearTimeout(toastTimer)
    toastTimer = setTimeout(() => { toastEl.hidden = true }, 1500)
  }

  // ---------- inline notes ----------
  // Pins either show only their number (click for the note) or the note text inline (body.inline-notes).
  // Projects style the inline look in screens.css; board.css only supplies the text via ::after.
  const inlineBtnEl = document.getElementById('inline-btn')

  function setInline(on, announce = false) {
    document.body.classList.toggle('inline-notes', on)
    inlineBtnEl.setAttribute('aria-pressed', String(on))
    inlineBtnEl.title = `Notes: ${on ? 'inline' : 'pins'} · click to switch to ${on ? 'pins' : 'inline'} (N)`
    localStorage.setItem(INLINE_KEY, on ? '1' : '0')
    const url = new URL(location.href)
    url.searchParams.set('notes', on ? 'inline' : 'pins')
    history.replaceState(null, '', url)
    hideNote()
    syncInlinePops(on, announce)
    if (announce)
      toast(`Notes: ${on ? 'inline' : 'pins'}`)
  }

  // ---------- mobile nav bar ----------
  const navBtnEl = document.getElementById('nav-btn')
  const navBarEl = document.getElementById('nav-bar')
  const navPagesEl = document.getElementById('nav-pages')
  const navVariantsEl = document.getElementById('nav-variants')
  const navPageBtnEl = document.getElementById('nav-page-btn')
  const navPinLabelEl = document.getElementById('nav-pin-label')

  function renderNavLists() {
    navPagesEl.innerHTML = window.ROWS.map((r, i) => `
      <button data-goto-row="${i}">
        <span class="nav-no">${r.no}</span>
        <span class="nav-title">${r.title}</span>
      </button>`).join('')
    if (window.VARIANTS.length > 1) {
      navVariantsEl.hidden = false
      navVariantsEl.innerHTML = window.VARIANTS.map((v, i) => `
        <button data-goto-col="${i}">${v.name.split('·')[0].trim()}</button>`).join('')
    }
    updateNavUI()
  }

  function updateNavUI() {
    if (!navPageBtnEl)
      return
    const total = String(window.ROWS.length).padStart(2, '0')
    navPageBtnEl.textContent = page ? `${window.ROWS[page.r].no} / ${total} ▾` : `00 / ${total} ▾`
    navPagesEl.querySelectorAll('[data-goto-row]').forEach((b, i) => {
      b.classList.toggle('on', page?.r === i)
    })
    const activeVariant = page ? Number(cellAt(page.r, page.c)?.dataset.variant ?? 0) : 0
    navVariantsEl.querySelectorAll('[data-goto-col]').forEach((b, i) => {
      b.classList.toggle('on', activeVariant === i)
    })
    const scope = (page && cellAt(page.r, page.c))
      || notePin?.closest('.cell')
      || pinScope
      || boardEl.querySelector('.cell:has([data-note])')
    const pins = scope ? [...scope.querySelectorAll('[data-note]')] : []
    const cur = notePin ? pins.indexOf(notePin) : -1
    navPinLabelEl.textContent = cur >= 0 ? `# ${cur + 1}/${pins.length}` : (pins.length ? `# 0/${pins.length}` : '# —')
    navPinLabelEl.classList.toggle('on', cur >= 0)
  }

  function setNav(open) {
    navBarEl.hidden = !open
    navBtnEl.classList.toggle('on', open)
    navBtnEl.setAttribute('aria-expanded', String(open))
    document.body.classList.toggle('nav-open', open)
    if (!open)
      setNavPages(false)
    else
      setHelp(false)
  }

  function setNavPages(open) {
    navPagesEl.hidden = !open
    navPageBtnEl.setAttribute('aria-expanded', String(open))
  }

  navBarEl.addEventListener('pointerdown', e => e.stopPropagation())
  navPagesEl.addEventListener('pointerdown', e => e.stopPropagation())
  navBarEl.addEventListener('click', (e) => {
    const act = e.target.closest?.('[data-nav]')?.dataset.nav
    const col = e.target.closest?.('[data-goto-col]')?.dataset.gotoCol
    if (col !== undefined) {
      const r = page?.r ?? 0
      const target = boardEl.querySelector(`.cell[data-row="${r}"][data-variant="${Number(col)}"]`)
      gotoPage(r, target ? Number(target.dataset.col) : Number(col))
      return
    }
    if (act === 'prev-page') {
      setNavPages(false)
      step(-1, 0)
    }
    else if (act === 'next-page') {
      setNavPages(false)
      step(1, 0)
    }
    else if (act === 'pages') {
      setNavPages(navPagesEl.hidden)
    }
    else if (act === 'prev-pin') {
      setNavPages(false)
      stepPin(-1)
    }
    else if (act === 'next-pin') {
      setNavPages(false)
      stepPin(1)
    }
  })
  navPagesEl.addEventListener('click', (e) => {
    const row = e.target.closest?.('[data-goto-row]')?.dataset.gotoRow
    if (row === undefined)
      return
    gotoPage(Number(row), page?.c ?? 0)
    setNavPages(false)
  })
  document.addEventListener('pointerdown', (e) => {
    if (!navPagesEl.hidden && !e.target.closest?.('#nav-pages, #nav-page-btn'))
      setNavPages(false)
  })

  // ---------- help ----------
  function setHelp(open) {
    helpEl.hidden = !open
    toolbarEl.querySelector('[data-act=help]').classList.toggle('on', open)
    if (open)
      setNav(false)
  }

  helpEl.querySelectorAll('[data-mod]').forEach((el) => {
    el.textContent = IS_MAC ? '⌘' : 'Ctrl'
  })
  helpEl.addEventListener('pointerdown', e => e.stopPropagation())
  document.addEventListener('pointerdown', (e) => {
    if (!helpEl.hidden && !e.target.closest?.('#help, [data-act=help]'))
      setHelp(false)
  })

  // ---------- toolbar ----------
  // Tab cycles through the numbered pins only; the toolbar is for mouse, touch and shortcuts.
  toolbarEl.querySelectorAll('button').forEach(b => b.tabIndex = -1)
  navBarEl.querySelectorAll('button').forEach(b => b.tabIndex = -1)
  toolbarEl.addEventListener('pointerdown', e => e.stopPropagation())
  toolbarEl.addEventListener('click', (e) => {
    const act = e.target.closest?.('[data-act]')?.dataset.act
    if (act === 'out')
      zoomCenter(1 / 1.2)
    else if (act === 'in')
      zoomCenter(1.2)
    else if (act === 'fit')
      fit()
    else if (act === 'actual')
      zoomCenter(1 / view.z)
    else if (act === 'nav')
      setNav(navBarEl.hidden)
    else if (act === 'inline')
      setInline(!document.body.classList.contains('inline-notes'), true)
    else if (act === 'mode')
      toggleMode()
    else if (act === 'help')
      setHelp(helpEl.hidden)
  })

  // ---------- keys ----------
  window.addEventListener('keydown', (e) => {
    if (e.target.closest?.('input, textarea, [contenteditable]'))
      return
    if (e.code === 'Space') {
      if (!e.repeat) {
        spaceHeld = true
        canvasEl.classList.add('pan-ready')
      }
      e.preventDefault()
      return
    }
    if (e.key === 'Escape') {
      if (pageBuf) {
        clearPageBuf()
        toastEl.hidden = true
        return
      }
      if (notePin) {
        notePin.blur()
        return hideNote()
      }
      if (!helpEl.hidden)
        return setHelp(false)
      if (page)
        clearPage()
      return
    }
    if (e.metaKey || e.ctrlKey || e.altKey)
      return
    if (e.key === 'Enter' && pageBuf) {
      e.preventDefault()
      return commitPageBuf()
    }
    if (/^[0-9]$/.test(e.key)) {
      if (!pageBuf && e.key === '0')
        return zoomCenter(1 / view.z)
      return pushPageDigit(e.key)
    }
    if (e.key === 'Tab') {
      e.preventDefault()
      return stepPin(e.shiftKey ? -1 : 1)
    }
    if (e.key === ']') {
      e.preventDefault()
      return stepPin(1)
    }
    if (e.key === '[') {
      e.preventDefault()
      return stepPin(-1)
    }
    const arrows = { ArrowUp: [-1, 0], ArrowDown: [1, 0], ArrowLeft: [0, -1], ArrowRight: [0, 1] }
    if (arrows[e.key]) {
      e.preventDefault()
      return step(...arrows[e.key])
    }
    if (e.key === '?')
      setHelp(helpEl.hidden)
    else if (e.key === '+' || e.key === '=')
      zoomCenter(1.2)
    else if (e.key === '-' || e.key === '_')
      zoomCenter(1 / 1.2)
    else if (e.key === 'f' || e.key === 'F')
      fit()
    else if (e.key === 'n' || e.key === 'N')
      setInline(!document.body.classList.contains('inline-notes'), true)
    else if (e.key === 't' || e.key === 'T')
      toggleMode()
  })

  window.addEventListener('keyup', (e) => {
    if (e.code === 'Space') {
      spaceHeld = false
      canvasEl.classList.remove('pan-ready')
    }
  })

  setMode(new URLSearchParams(location.search).get('mode') || localStorage.getItem(MODE_KEY) || 'light')
  renderBoard()
  renderNavLists()
  const notesParam = new URLSearchParams(location.search).get('notes')
  setInline(notesParam ? notesParam === 'inline' : localStorage.getItem(INLINE_KEY) === '1')
  if (!restoreView())
    fit()
})()
