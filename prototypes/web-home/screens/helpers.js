// Shared components & helpers for typo.yuler.cc homepage layout board.
window.SCREENS = window.SCREENS || {}

window.TYPO = (function () {
  function esc(str) {
    return String(str).replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;')
  }

  function pin(no, note, opts) {
    const o = opts || {}
    const cls = 'pin' + (o.right ? ' pin-r' : '') + (o.cls ? ' ' + o.cls : '')
    const style = o.style ? ` style="${o.style}"` : ''
    return `<span class="${cls}" data-note="${esc(note)}"${style}>${no}</span>`
  }

  function notes(items) {
    if (!items || !items.length) return ''
    return `<ol class="note-list note">${items.map((t, i) => `<li><b>${i + 1}</b>${t}</li>`).join('')}</ol>`
  }

  function ambient(compact) {
    const dots = [
      { l: '12%', t: '18%', s: 3, dx: '12px', dy: '-14px', dur: '11s', del: '0s' },
      { l: '24%', t: '38%', s: 2, dx: '-10px', dy: '-18px', dur: '14s', del: '-3s' },
      { l: '38%', t: '14%', s: 2.5, dx: '16px', dy: '10px', dur: '13s', del: '-5s' },
      { l: '62%', t: '16%', s: 3, dx: '-14px', dy: '-12px', dur: '12s', del: '-2s' },
      { l: '78%', t: '28%', s: 2, dx: '10px', dy: '-16px', dur: '15s', del: '-7s' },
      { l: '86%', t: '14%', s: 2.5, dx: '-12px', dy: '14px', dur: '10s', del: '-4s' },
      { l: '48%', t: '44%', s: 2, dx: '8px', dy: '-10px', dur: '16s', del: '-6s' },
      { l: '18%', t: '62%', s: 2, dx: '14px', dy: '-12px', dur: '13s', del: '-1s' },
      { l: '82%', t: '58%', s: 2.5, dx: '-14px', dy: '-10px', dur: '11s', del: '-8s' },
    ]
    const list = compact ? dots.slice(0, 6) : dots
    return `
      <div class="ambient" aria-hidden="true">
        <div class="ambient-grid"></div>
        <div class="ambient-glow"></div>
        ${list.map(d => `<span class="p-dot" style="left:${d.l};top:${d.t};width:${d.s}px;height:${d.s}px;--dx:${d.dx};--dy:${d.dy};--dur:${d.dur};--del:${d.del}"></span>`).join('')}
      </div>
    `
  }

  function brandLogo() {
    return `
      <div class="brand">
        <img class="brand-logo logo-light" src="../../packages/logo/assets/brand-light.svg" alt="Typo" />
        <img class="brand-logo logo-dark" src="../../packages/logo/assets/brand-dark.svg" alt="Typo" />
      </div>
    `
  }

  function header(v, showPin) {
    const isPhone = v === 'iphone'
    const isPad = v === 'ipad'
    return `
      <header class="site-hdr">
        ${brandLogo()}
        <div class="hdr-right" style="position:relative">
          ${isPhone ? '' : `
            <nav class="nav-links">
              <span>文档</span>
              <span>博客</span>
              <span>下载</span>
              ${isPad ? '' : '<span>GitHub ↗</span>'}
            </nav>
          `}
          <div class="nav-actions">
            ${isPhone ? '<span class="nav-chip">中文</span><span class="nav-icon-btn">◐</span><span class="nav-icon-btn">☰</span>' : `
              <span class="nav-chip">中文 ▾</span>
              <span class="nav-icon-btn">◐</span>
            `}
          </div>
          ${showPin ? pin(1, isPhone ? 'iPhone 顶栏折叠导航至抽屉，右侧保留语言与明暗切换' : '顶栏采用左 Logo + 右侧导航与控件对齐（不居中）', { right: true, style: 'top:-8px;right:-6px' }) : ''}
        </div>
      </header>
    `
  }

  function cliBar(v, opts) {
    const o = opts || {}
    const isPhone = v === 'iphone'
    const tab = o.tab || 'desktop'
    const copied = !!o.copied
    const cmd = tab === 'cli'
      ? 'curl -fsSL https://typo.yuler.cc/install.sh | sh'
      : 'curl -fsSL https://typo.yuler.cc/install-desktop.sh | sh'
    return `
      <div class="cli-box">
        ${isPhone && o.compactPhone ? `
          <div class="cli-top">
            <span>桌面终端一键安装（可复制发给自己）</span>
            <span>install.sh ↗</span>
          </div>
        ` : `
          <div class="cli-top">
            <div class="seg">
              <span class="seg-item ${tab === 'desktop' ? 'on' : ''}">桌面端 + CLI</span>
              <span class="seg-item ${tab === 'cli' ? 'on' : ''}">仅 CLI</span>
            </div>
            <span>查看脚本 ↗</span>
          </div>
        `}
        <div class="cli-bar">
          <span class="cli-cmd code"><em>$</em>${cmd}</span>
          <span class="copy-btn ${copied ? 'ok' : ''}">${copied ? '已复制 ✓' : '复制'}</span>
        </div>
        ${o.pinHtml || ''}
      </div>
    `
  }

  function frameWrap(v, html, opts) {
    const o = opts || {}
    const preset = v === 'pc' ? 'browser' : v === 'ipad' ? 'tablet' : 'phone'
    const frameOpts = {
      url: 'https://typo.yuler.cc',
      cls: o.cls || '',
    }
    return BOARD.frame(preset, html, frameOpts)
  }

  return { pin, notes, ambient, brandLogo, header, cliBar, frameWrap }
})()
