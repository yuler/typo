// Screen renderers for the desktop layout board.
// window.ROWS = screens (board rows); window.VARIANTS = platforms (board columns).
// Each variant has `cls` (`plat-mac` / `plat-linux` / `plat-win`): board.js tags its cells so
// style.css can give each column its native neutrals, fonts and radii (the accent is Apple blue everywhere).
// Everything is a placeholder: blocks name the slot, grey bars stand in for text.
(function () {
  // ---------- primitives ----------
  const B = (t = '', s = '', c = '', st = '') =>
    `<div class="blk ${c}" style="${st}">${t ? `<div class="blk-title">${t}</div>` : ''}${s ? `<div class="blk-sub">${s}</div>` : ''}</div>`
  const L = (text, c = '', st = '') => `<div class="ln ${c}" style="${st}">${text}</div>`
  const chips = (items, on = 0, c = '') =>
    `<div class="chips ${c}">${items.map((t, i) => `<span class="chip ${i === on ? 'on' : ''}">${t}</span>`).join('')}</div>`
  const toggle = on => `<span class="toggle ${on ? 'on' : ''}"></span>`
  const anno = (n, text, st) => `<div class="anno" style="${st}"><b>${n}</b>${text}</div>`
  const tag = (t, c = '') => `<span class="tag ${c}">${t}</span>`
  const kc = (...ks) => `<span class="kcs">${ks.map(k => `<span class="kc">${k}</span>`).join('')}</span>`
  const check = (on, label) => `<span class="check"><i class="${on ? '' : 'off'}"></i>${label}</span>`
  const radio = (on, label) => `<span class="check radio"><i class="${on ? '' : 'off'}"></i>${label}</span>`
  const code = lines => `<pre class="code">${lines.join('\n')}</pre>`
  const lights = '<div class="lights"><i></i><i></i><i></i></div>'
  const spacer = '<div class="grow"></div>'

  // Text placeholder: one line of grey bars; `ins` marks inserted words (accent), `del` removed words (outlined).
  function text(widths, c = '') {
    return `<div class="dl ${c}">${widths.map((w) => {
      const [n, k] = String(w).split(':')
      return `<i class="${k || ''}" style="width:${n}%"></i>`
    }).join('')}</div>`
  }
  const para = (rows, c) => rows.map(r => text(r, c)).join('')
  const ORIGINAL = [[30, '14:del', 40], [22, 50, '18:del'], [44, 30]]
  const POLISHED = [[30, '16:ins', 40], [22, 50, '12:ins'], [44, '20:ins']]

  // Body of "another app" with a text selection (`ghost` = streamed preview under it, `del` = selection being replaced).
  function docLines({ ghost = false } = {}) {
    const line = (w, c = '') => `<div class="tl ${c}" style="width:${w}%"></div>`
    return `<div class="host-body">
      ${line(92)}${line(86)}${line(64)}
      <div style="height:14px"></div>
      ${line(90)}${line(95, ghost ? 'sel del' : 'sel')}${line(88, ghost ? 'sel del' : 'sel')}${line(52, ghost ? 'sel del' : 'sel')}
      ${ghost ? `${line(93, 'ghost')}${line(84, 'ghost')}${line(40, 'ghost')}` : ''}
      <div style="height:14px"></div>
      ${line(80)}${line(93)}${line(70)}${line(40)}
    </div>`
  }

  // ---------- shared sample data ----------
  const SLASH = [
    ['/p', 'Polish', 'polish, po', 'Polish and fix grammar'],
    ['/t', 'Translate', 'tr, translate', 'Translate to English'],
    ['/s', 'Shorter', 'short', 'Make it shorter'],
    ['/f', 'Formal', 'formal', 'Rewrite in a formal tone'],
  ]

  // =====================================================================
  // macOS · Menu bar
  // =====================================================================
  function macWin(w, h, bar, body, c = '') {
    return `<div class="win ${c}" style="width:${w}px;height:${h}px">
      <div class="tb">${lights}${bar}</div>
      <div class="win-body">${body}</div>
    </div>`
  }

  function macDesk(body, { trayOn = false } = {}) {
    return `<div class="win desk" style="width:880px;height:560px">
      <div class="menubar"><b class="apple">●</b><strong>Notes</strong><span>File</span><span>Edit</span><span>View</span><span>Window</span>${spacer}<span class="tray ${trayOn ? 'on' : ''}">T</span><span>⌕</span><span>Tue 14:02</span></div>
      <div class="win-body desk-body">${body}
        <div class="dock">${'<i></i>'.repeat(7)}<i class="typo">T</i></div>
      </div>
    </div>`
  }

  const macNotes = (st, opts) => `<div class="host" style="${st}"><div class="titlebar">${lights}<span>Untitled — Notes</span></div>${docLines(opts)}</div>`

  function macPopover() {
    return `<div class="float popover" style="right:66px;top:8px;width:330px">
      <div class="row" style="align-items:center">${B('T', '', 'inv c', 'width:26px;min-height:26px;padding:0;border-radius:7px')}<b style="font-size:13px">typo</b>${tag('● Ready', 'ok')}${spacer}${tag('Typo Cloud ⌄', 'plain')}</div>
      <div class="pop-keys">
        <div class="col" style="gap:4px;align-items:center">${kc('⌘', '⇧', 'X')}${L('refine', 'dim')}</div>
        <div class="col" style="gap:4px;align-items:center">${kc('⌘', '⇧', '/')}${L('quick pick', 'dim')}</div>
      </div>
      <div class="row pop-stats"><div><b>1,284</b>polished</div><div><b>32h</b>saved</div><div><b>4/10</b>prompts</div></div>
      ${L('RECENT', 'cap', 'margin:2px 0 0')}
      ${[['/p', '14:58'], ['/t', '14:51'], ['default', '14:44']].map(([k, t], i) => `<div class="pop-item ${i === 0 ? 'on' : ''}">${tag(k)}<div class="grow">${text([70, 20])}</div>${L(t, 'dim')}</div>`).join('')}
      <div class="row pop-foot">${B('History…', '', 'ghost c grow')}${B('Settings…', '', 'ghost c grow')}${B('Quit', '', 'ghost c grow')}</div>
    </div>`
  }

  const macTabs = active => `<div class="prefs-tabs">${['General', 'Shortcuts', 'Prompts', 'AI', 'Account', 'About']
    .map(t => `<div class="ptab ${t === active ? 'on' : ''}"><i></i>${t}</div>`)
    .join('')}</div>`
  const macPrefs = (active, body) => macWin(680, 500, `<div class="tb-title">${active}</div>`, `<div class="col grow gap0">${macTabs(active)}${body}</div>`, 'prefs')

  const MacOS = {
    cls: 'plat-mac',
    name: 'macOS · Menu bar',
    concept: '没有「主窗口」。typo 住在菜单栏里：点图标弹出 popover 看状态和最近记录；历史是一个独立的阅读窗口；设置用标准的 macOS 设置窗口（顶部图标 tab）。',
    traits: ['日常只用快捷键 ⌘⇧X / ⌘⇧/，打开 App 的次数很少', '历史窗口以「对比阅读」为中心，下方是胶片式列表', '提示词和设置都在 Settings 窗口里，用原生表格和表单', '浮层：刘海处的状态胶囊 + 直接在原文下方预览结果'],
    screens: {
      home: () => macDesk(`
        ${macNotes('left:24px;top:30px;width:440px;height:380px')}
        ${macPopover()}
        ${anno('1', '点菜单栏图标弹出 · 这就是「主页」', 'right:66px;top:470px')}`, { trayOn: true }),

      history: () => macWin(880, 560, `<div class="tb-title" style="flex:none;margin:0 8px">History</div><div class="tb-center">${B('⌕  Search', '', 'solid', 'width:260px;min-height:26px;padding:3px 10px')}</div>${spacer}${chips(['all', 'today', 'week', 'month'], 0)}`, `
        <div class="col grow gap0">
          <div class="row hist-meta">${tag('/t translate')}${L('Today 14:51 · 1.2s', 'dim', 'align-self:center')}${spacer}${B('Copy', '', 'inv c', 'width:72px;min-height:26px;padding:3px')}${B('Delete', '', 'ghost outline c', 'width:72px;min-height:26px;padding:3px')}</div>
          <div class="row grow compare">
            <div class="col grow side">${L('ORIGINAL', 'cap', 'margin:0')}${para([...ORIGINAL, ...ORIGINAL, [50, 20]], 'muted')}</div>
            <div class="col grow side">${L('POLISHED', 'cap', 'margin:0')}${para([...POLISHED, ...POLISHED, [50, '16:ins']])}</div>
          </div>
          <div class="strip">
            ${L('TODAY', 'cap strip-day')}
            ${[0, 1, 2, 3].map(i => `<div class="scard ${i === 1 ? 'on' : ''}">${tag(SLASH[i][0])}${text([80])}${text([50])}</div>`).join('')}
            ${L('YESTERDAY', 'cap strip-day')}
            ${[0, 1].map(i => `<div class="scard">${tag(SLASH[i + 2][0])}${text([70])}${text([40])}</div>`).join('')}
            <div class="scard more">← older</div>
          </div>
        </div>`),

      prompts: () => macPrefs('Prompts', `
        <div class="lform" style="padding:16px 24px 8px">
          <span class="lab">Default prompt:</span>${B('', '没有 slash key 时使用 · 2 行', 'solid', 'height:44px')}
        </div>
        <div class="col grow" style="padding:4px 24px 16px;gap:8px">
          <div class="table">
            <div class="tr th"><span>Key</span><span>Aliases</span><span>Instruction</span></div>
            ${SLASH.map(([k, , a, ins], i) => `<div class="tr ${i === 1 ? 'on' : ''}"><span>${k}</span><span>${a}</span><span>${ins}</span></div>`).join('')}
            <div class="table-foot"><span>＋</span><span>−</span>${spacer}<em>4 of 10</em></div>
          </div>
          ${B('Instruction · /t', '选中行的完整指令 · 多行', 'solid grow')}
          ${L('Tip: 在选中文字开头或结尾加上 /t 即可使用这条指令', 'dim')}
        </div>`),

      settings: () => macPrefs('General', `
        <div class="lform" style="padding:22px 40px">
          <span class="lab">Startup:</span>${check(true, 'Launch typo at login')}
          <span class="lab">Selection:</span>${check(true, 'Select all when nothing is selected')}
          <span class="lab">Result:</span>${check(false, 'Copy result to clipboard')}
          <span class="sep"></span><span class="sep"></span>
          <span class="lab">Indicator:</span><div class="col" style="gap:6px">${radio(false, 'Pinned · 一直显示')}${radio(true, 'Auto · 工作时显示')}${radio(false, 'Silent · 只在菜单栏')}</div>
          <span class="sep"></span><span class="sep"></span>
          <span class="lab">Language:</span>${B('中文 ⌄', '', 'solid', 'width:150px;min-height:24px;padding:3px 10px')}
          <span class="lab">Logs:</span>${B('Open log folder', '', 'ghost outline c', 'width:150px;min-height:24px;padding:3px 10px')}
        </div>`),

      overlays: () => macDesk(`
        <div class="notch"><i class="spin"></i>Polishing · 1.2s<span class="bar"></span></div>
        ${anno('1', 'indicator · 菜单栏中间的状态胶囊', 'left:50%;top:44px;transform:translateX(-50%)')}
        ${macNotes('left:24px;top:76px;width:520px;height:400px', { ghost: true })}
        <div class="float menu" style="left:420px;top:180px;width:230px">
          ${B('› type a prompt…', '', 'solid row-line')}
          ${SLASH.map(([k, n], i) => B(`${k}   ${n}`, '', i === 1 ? 'acc row-line' : 'ghost row-line')).join('')}
        </div>
        ${anno('2', 'quick pick · 贴着选区的菜单', 'left:420px;top:350px')}
        <div class="float accept" style="left:40px;top:388px">${L('Tab accept', '', 'font-weight:600')}${L('⌘C copy', 'dim')}${L('Esc discard', 'dim')}</div>
        ${anno('3', '结果直接预览在原文下方', 'left:40px;top:424px')}`),
    },
  }

  // =====================================================================
  // Linux · Keyboard-first (modern Linux, with Omarchy as the reference desktop)
  // =====================================================================
  // Omarchy desktop: Hyprland tiles with gaps, a thin top bar, no window decorations.
  function lDesk(body, { status = 'ready' } = {}) {
    const ws = [1, 2, 3, 4, 5].map(n => `<i class="${n === 2 ? 'on' : ''}">${n}</i>`).join('')
    return `<div class="win ldesk" style="width:880px;height:560px">
      <div class="lbar">
        <div class="ws">${ws}</div>
        <span class="lbar-mid">Tue 14:02</span>
        <div class="lbar-right"><span class="lmod ${status}">T ${status}</span><span>wifi</span><span>vol 60%</span><span>bat 87%</span></div>
      </div>
      <div class="win-body ldesk-body">${body}</div>
    </div>`
  }

  const lTile = (st, body, on = false) => `<div class="ltile ${on ? 'on' : ''}" style="${st}">${body}</div>`
  const lFull = (body, opts) => lDesk(lTile('inset:8px', body, true), opts)

  // One app window with tabs; the same header on every Linux page.
  const L_TABS = ['Home', 'History', 'Prompts', 'Settings']
  const lTool = (active, path, actions = '') =>
    `<div class="ltool"><div class="ltabs">${L_TABS.map((t, i) => `<span class="${t === active ? 'on' : ''}"><em>${i + 1}</em>${t}</span>`).join('')}</div>${path ? `<span class="path">${path}</span>` : ''}${spacer}${actions}</div>`
  const lHint = t => `<div class="lhint">${t}</div>`
  const lRow = (label, desc, control) => `<div class="form-row">${B(label, desc, 'plain grow')}${control}</div>`

  const Linux = {
    cls: 'plat-linux',
    name: 'Linux · Keyboard-first',
    concept: '键盘优先、跟随系统主题、适配平铺 WM。日常只用两个快捷键，在原 App 里选中文字直接按，焦点不离开原窗口；typo 窗口只用来看历史和改配置，是一个带 tab 的普通窗口，平铺时没有标题栏。以 Omarchy (Hyprland) 为参考桌面，GNOME / KDE 下同样成立。',
    traits: ['选区在任何 UI 出现前抓取：快捷键由 compositor 绑定，焦点留在原 App', 'Quick pick 顺序：抓选区 + 记住窗口 → 弹面板 → 切回原窗口 → 粘贴', '主窗口 = Home / History / Prompts / Settings 四个 tab，数字键切换', '状态：Omarchy 下进 omarchy-shell 状态栏模块，其他桌面用系统通知', '配色、字体、圆角都跟随系统 / Omarchy 主题'],
    screens: {
      home: () => lFull(`
        <div class="col grow gap0 lapp">
          ${lTool('Home', '', tag('typo-cloud', 'plain'))}
          <div class="row grow" style="padding:16px 18px;gap:18px">
            <div class="col" style="width:330px;gap:10px">
              <div class="lkeys">
                <div class="row" style="align-items:center">${kc('Ctrl', 'Shift', 'X')}${spacer}<b>Refine</b></div>
                <div class="row" style="align-items:center">${kc('Ctrl', 'Shift', '/')}${spacer}<b>Quick pick</b></div>
                ${L('在任意 App 里选中文字后按下', 'dim')}
              </div>
              <div class="row pop-stats lstats"><div><b>1,284</b>polished</div><div><b>32h</b>saved</div><div><b>4/10</b>prompts</div></div>
              ${B('Activity · 30 days', '柱状图占位', 'hatch grow')}
            </div>
            <div class="col grow" style="gap:2px">
              ${L('RECENT', 'cap')}
              ${[['14:58', 0], ['14:51', 1], ['14:44', 2], ['14:37', 3], ['14:30', 0], ['14:22', 1]].map(([t, k], i) => `<div class="lrow ${i === 0 ? 'on' : ''}"><span class="t">${t}</span>${tag(SLASH[k][0])}<div class="grow">${text([80])}</div></div>`).join('')}
              ${L('2 History 查看全部', 'dim', 'margin:6px 8px')}
            </div>
          </div>
          ${lHint('1–4 switch tab · ↵ open item · q close')}
        </div>`),

      history: () => lDesk(`
        ${lTile('left:8px;top:8px;width:276px;bottom:8px', docLines())}
        ${lTile('left:292px;top:8px;right:8px;bottom:8px', `
          <div class="col grow gap0 lapp">
            ${lTool('History', '', B('/  search', '', 'solid', 'width:120px;min-height:24px;padding:3px 8px'))}
            <div class="row grow gap0">
              <div class="llist">
                ${chips(['all', 'today', 'week', 'month'], 1)}
                ${L('TODAY', 'cap')}
                ${[['14:58', 0], ['14:51', 1], ['14:44', 2], ['14:37', 3], ['14:30', 0]].map(([t, k], i) => `<div class="lrow ${i === 1 ? 'on' : ''}"><span class="t">${t}</span>${tag(SLASH[k][0])}<div class="grow">${text([75])}</div></div>`).join('')}
                ${L('YESTERDAY', 'cap')}
                ${[['18:02', 2], ['17:40', 3]].map(([t, k]) => `<div class="lrow"><span class="t">${t}</span>${tag(SLASH[k][0])}<div class="grow">${text([60])}</div></div>`).join('')}
              </div>
              <div class="col grow ldiff">
                <div class="row" style="align-items:center">${tag('/t translate')}${L('14:51 · 1.2s', 'dim')}${spacer}${L('y copy · dd delete', 'dim')}</div>
                ${ORIGINAL.map(r => `<div class="dfl del"><b>−</b>${text(r, 'muted')}</div>`).join('')}
                ${POLISHED.map(r => `<div class="dfl add"><b>+</b>${text(r)}</div>`).join('')}
                ${ORIGINAL.slice(0, 2).map(r => `<div class="dfl del"><b>−</b>${text(r, 'muted')}</div>`).join('')}
                ${POLISHED.slice(0, 2).map(r => `<div class="dfl add"><b>+</b>${text(r)}</div>`).join('')}
              </div>
            </div>
            ${lHint('j/k move · / search · tab filter · y copy · dd delete · q close')}
          </div>`, true)}
        ${anno('1', '平铺：窗口随 tile 伸缩，没有标题栏', 'left:300px;bottom:40px')}
        ${anno('2', 'unified diff 对比', 'right:20px;top:100px')}`),

      prompts: () => lFull(`
        <div class="col grow gap0 lapp">
          ${lTool('Prompts', '~/.config/typo/settings.json', `${B('Open in $EDITOR', '', 'ghost outline c', 'min-height:24px;padding:3px 10px')}${B('＋ New', '', 'inv c', 'min-height:24px;padding:3px 12px')}`)}
          <div class="row grow gap0">
            <div class="llist" style="width:250px">
              ${L('DEFAULT', 'cap')}
              <div class="lrow"><span class="t">—</span><span class="grow">Default prompt</span></div>
              ${L('SLASH · 4/10', 'cap')}
              ${SLASH.map(([k, n], i) => `<div class="lrow ${i === 1 ? 'on' : ''}">${tag(k)}<span class="grow">${n}</span></div>`).join('')}
            </div>
            <div class="col grow" style="padding:14px 18px;gap:8px">
              <div class="row">${B('Key', '/t', 'solid', 'width:110px')}${B('Aliases', 'tr, translate', 'solid grow')}</div>
              ${B('Instruction', '多行文本', 'solid grow')}
              ${L('CLI', 'cap', 'margin:2px 0 0')}
              ${code(['$ typo prompts update /t --value "Translate to English"'])}
            </div>
          </div>
          ${lHint('n new · e edit · o open in $EDITOR · dd delete · 文件改动后自动重新加载')}
        </div>`),

      settings: () => lFull(`
        <div class="col grow gap0 lapp">
          ${lTool('Settings', '~/.config/typo/settings.json', B('Open in $EDITOR', '', 'ghost outline c', 'min-height:24px;padding:3px 10px'))}
          <div class="row grow" style="padding:12px 18px;gap:18px">
            <div class="col grow" style="gap:4px">
              ${L('BEHAVIOUR', 'cap')}
              <div class="group">
                ${lRow('Start with session', 'systemd --user 服务', toggle(true))}
                ${lRow('Auto select', '没选中文字时先全选', toggle(true))}
                ${lRow('Copy result', '结果同时写入剪贴板', toggle(false))}
              </div>
              ${L('STATUS', 'cap')}
              <div class="group">
                ${lRow('Show status in', 'Omarchy 状态栏 / 系统通知 / 关闭', B('Status bar ⌄', '', 'solid', 'width:118px;min-height:24px;padding:3px 8px'))}
              </div>
              ${L('PROVIDER', 'cap')}
              <div class="group">
                ${lRow('AI provider', 'typo · ollama · deepseek', B('typo ⌄', '', 'solid', 'width:118px;min-height:24px;padding:3px 8px'))}
                ${lRow('Appearance', '跟随系统主题，不单独设置', tag('follow system', 'plain'))}
              </div>
            </div>
            <div class="col grow" style="gap:4px">
              ${L('SHORTCUTS', 'cap')}
              <div class="group" style="padding:10px 14px">
                ${L('Wayland 下全局快捷键由桌面 / compositor 绑定：', 'dim', 'white-space:normal;margin-bottom:6px')}
                <div class="form-row">${B('Refine selection', 'typo refine -s -p', 'plain grow')}${kc('Ctrl', 'Shift', 'X')}</div>
                <div class="form-row">${B('Quick pick', 'typo pick（待新增：先抓选区，再弹面板）', 'plain grow')}${kc('Ctrl', 'Shift', '/')}</div>
                <div class="row" style="margin-top:8px">${B('Copy command', '', 'ghost outline c grow', 'min-height:24px;padding:3px')}${B('Register via portal', 'GNOME / KDE', 'ghost outline c grow', 'min-height:24px;padding:3px')}</div>
              </div>
              ${L('LOGS', 'cap')}
              ${code(['$ journalctl --user -u typo -f'])}
            </div>
          </div>
        </div>`),

      overlays: () => lDesk(`
        ${lTile('left:8px;top:8px;right:8px;bottom:8px', docLines({ ghost: true }), true)}
        <div class="notify" style="right:14px;top:10px">
          <div class="row" style="align-items:center"><b>typo</b>${spacer}${L('now', 'dim')}</div>
          <div class="row" style="align-items:center;gap:8px"><span class="spin"></span>${L('Translating selection · 1.2s', '')}</div>
          <span class="nbar"></span>
        </div>
        ${anno('1', '其他桌面：系统通知 · Omarchy：状态栏模块变色', 'right:14px;top:96px')}
        <div class="launcher" style="left:50%;top:150px;transform:translateX(-50%);width:420px">
          <div class="l-in"><span class="dim">›</span><span><u>/t</u>r</span><span class="caret"></span>${spacer}${tag('Notes · 3 lines', 'plain')}</div>
          ${SLASH.slice(1, 3).map(([k, n, , ins], i) => `<div class="l-row ${i === 0 ? 'on' : ''}">${tag(k)}<span class="grow">${n}</span><span class="dim">${ins}</span></div>`).join('')}
          <div class="l-row">${tag('↵', 'plain')}<span class="grow">Run “/tr” as typed prompt</span></div>
          <div class="l-foot">↵ replace in Notes · esc cancel</div>
        </div>
        ${anno('2', 'Ctrl+Shift+/ 唤起 quick pick · 打开前已抓好选区', 'left:50%;top:330px;transform:translateX(-50%)')}
        ${anno('3', '选完后切回 Notes 再粘贴，原文保留在历史', 'left:30px;top:250px')}`, { status: 'working' }),
    },
  }

  // =====================================================================
  // Windows 11 · Fluent
  // =====================================================================
  const caps = '<span class="caps"><i>—</i><i>▢</i><i class="x">✕</i></span>'

  function wWin(title, body, { w = 880, h = 560, search = '', st = '' } = {}) {
    return `<div class="win wwin" style="${st || `width:${w}px;height:${h}px`}">
      <div class="wtb"><i class="appico">T</i><span>${title}</span>
        ${search ? `<div class="wtb-search">${B(`⌕  ${search}`, '', 'solid', 'width:280px;min-height:26px;padding:3px 10px')}</div>` : ''}
        ${spacer}${caps}</div>
      <div class="win-body">${body}</div>
    </div>`
  }

  function wDesk(body) {
    return `<div class="win wdesk" style="width:880px;height:560px">
      <div class="win-body wdesk-body">${body}</div>
      <div class="taskbar">
        <div class="tb-apps"><i class="start"><b></b><b></b><b></b><b></b></i><i class="srch">⌕  Search</i><i></i><i></i><i class="open"></i><i></i></div>
        <div class="tb-tray"><span>⌃</span><i class="typo">T</i><span>wifi</span><span>vol</span><div class="clock">14:02<br>2026/12/8</div></div>
      </div>
    </div>`
  }

  const wNotepad = (st, opts) => `<div class="host whost" style="${st}"><div class="wtb"><i class="appico np"></i><span>Untitled - Notepad</span>${spacer}${caps}</div>${docLines(opts)}</div>`
  const combo = (t, w = 130) => B(`${t}`, '', 'solid combo', `width:${w}px;min-height:28px;padding:4px 10px`)
  const wtoggle = on => `<span class="wtg">${on ? 'On' : 'Off'}${toggle(on)}</span>`
  const wcard = (title, desc, control, c = '') => `<div class="wcard ${c}"><i class="wic"></i><div class="grow col" style="gap:1px"><b>${title}</b><span>${desc}</span></div>${control}</div>`

  function wSettings(active, content) {
    const nav = ['General', 'Shortcuts', 'Prompts', 'AI provider', 'Account', 'About']
      .map(t => `<div class="wnav-i ${t === active ? 'on' : ''}"><i></i>${t}</div>`)
      .join('')
    return wWin('Settings', `<div class="row grow gap0">
      <div class="wnav">
        <div class="row" style="align-items:center;gap:10px;margin:2px 0 8px">${B('YU', '', 'inv c', 'width:40px;min-height:40px;border-radius:50%;padding:0')}<div class="col" style="gap:0"><b style="font-size:12px">Yule</b>${L('yule@typo.sh', 'dim')}</div></div>
        ${B('⌕  Find a setting', '', 'solid', 'min-height:28px;padding:4px 10px;margin-bottom:6px')}
        ${nav}
      </div>
      <div class="col grow wcontent"><div class="wh">${active}</div>${content}</div>
    </div>`)
  }

  const Windows = {
    cls: 'plat-win',
    name: 'Windows 11 · Fluent',
    concept: '遵循 Windows 11 / WinUI 3：托盘图标 + 弹出面板 (flyout)，Mica 材质；历史用 list-details；设置照搬「设置」App 的结构：左侧导航 + 设置卡片。快捷键用 Ctrl，而不是 ⌘。',
    traits: ['托盘 flyout 从任务栏右下角弹出，类似快速设置', '标题栏内嵌搜索框，右侧是标准的最小化 / 最大化 / 关闭', '设置卡片：图标 + 标题 + 说明 + 右侧控件，可展开', '状态用光标旁的小胶囊 + toast 通知；quick pick 像 PowerToys Command Palette'],
    screens: {
      home: () => wDesk(`
        ${wNotepad('left:30px;top:24px;width:470px;height:360px')}
        <div class="flyout" style="right:10px;bottom:52px;width:350px">
          <div class="col" style="gap:12px;padding:14px">
            <div class="row" style="align-items:center">${B('T', '', 'inv c', 'width:28px;min-height:28px;padding:0;border-radius:6px')}<b style="font-size:13px">typo</b>${tag('Ready', 'ok')}${spacer}${combo('Typo Cloud  ⌄', 124)}</div>
            <div class="row">
              <div class="wkey grow">${kc('Ctrl', 'Shift', 'X')}<span>Refine</span></div>
              <div class="wkey grow">${kc('Ctrl', 'Shift', '/')}<span>Quick pick</span></div>
            </div>
            <div class="row pop-stats"><div><b>1,284</b>polished</div><div><b>32h</b>saved</div><div><b>4/10</b>prompts</div></div>
            ${L('Recent', '', 'font-weight:600;font-size:11px')}
            ${[['/p', '14:58'], ['/t', '14:51'], ['default', '14:44']].map(([k, t], i) => `<div class="pop-item ${i === 0 ? 'on' : ''}">${tag(k)}<div class="grow">${text([70, 20])}</div>${L(t, 'dim')}</div>`).join('')}
          </div>
          <div class="fly-foot">${B('History', '', 'ghost outline c', 'width:88px;min-height:28px;padding:4px')}${B('Settings', '', 'ghost outline c', 'width:88px;min-height:28px;padding:4px')}${spacer}${B('⋯', '', 'ghost c', 'width:32px;min-height:28px;padding:4px')}</div>
        </div>
        ${anno('1', '托盘图标 → flyout · 这就是「主页」', 'right:370px;bottom:60px')}`),

      history: () => wWin('typo — History', `
        <div class="row grow gap0">
          <div class="wlist">
            ${combo('This week  ⌄', 150)}
            ${L('Today', 'wgrp')}
            ${[0, 1, 2].map(i => `<div class="witem ${i === 1 ? 'on' : ''}"><div class="col grow" style="gap:2px">${text([80])}<div class="row" style="gap:6px;align-items:center">${tag(SLASH[i][0])}${L(`14:${58 - i * 7} · 1.2s`, 'dim')}</div></div></div>`).join('')}
            ${L('Yesterday', 'wgrp')}
            ${[2, 3].map(i => `<div class="witem"><div class="col grow" style="gap:2px">${text([70])}<div class="row" style="gap:6px;align-items:center">${tag(SLASH[i][0])}${L('18:02 · 1.0s', 'dim')}</div></div></div>`).join('')}
            ${L('Load more', 'wlink')}
          </div>
          <div class="col grow wdetail">
            <div class="wcmd">${B('⧉  Copy', '', 'ghost c', 'width:80px;min-height:28px;padding:4px')}${B('🗑  Delete', '', 'ghost c', 'width:86px;min-height:28px;padding:4px')}${spacer}${tag('/t translate')}${L('Today 14:51 · 1.2s', 'dim', 'align-self:center')}${B('⋯', '', 'ghost c', 'width:32px;min-height:28px;padding:4px')}</div>
            <div class="wcard col" style="align-items:stretch;gap:6px">${L('Original', '', 'font-weight:600')}${para(ORIGINAL, 'muted')}</div>
            <div class="wcard col acc-edge grow" style="align-items:stretch;gap:6px">${L('Polished', '', 'font-weight:600')}${para([...POLISHED, ...POLISHED.slice(0, 2)])}</div>
          </div>
        </div>`, { search: 'Search history' }),

      prompts: () => wSettings('Prompts', `
        ${wcard('Default prompt', '没有 slash key 时使用', B('Edit', '', 'ghost outline c', 'width:70px;min-height:28px;padding:4px'))}
        <div class="row" style="align-items:center;margin-top:8px">${L('Slash prompts · 4 of 10', 'wsec')}${spacer}${B('＋  Add prompt', '', 'inv c', 'width:116px;min-height:28px;padding:4px')}</div>
        ${wcard('/p · Polish', 'Polish and fix grammar', L('⌄', 'dim'))}
        <div class="wcard exp">
          <div class="row" style="align-items:center;gap:12px"><i class="wic"></i><div class="grow col" style="gap:1px"><b>/t · Translate</b><span>Translate to English</span></div>${L('⌃', 'dim')}</div>
          <div class="wexp">
            <div class="row">${B('Key', '/t', 'solid', 'width:110px')}${B('Aliases', 'tr, translate', 'solid grow')}</div>
            ${B('Instruction', '多行文本', 'solid', 'height:60px')}
            <div class="row">${B('Remove', '', 'ghost outline c', 'width:80px;min-height:28px;padding:4px')}${spacer}${B('Save', '', 'inv c', 'width:80px;min-height:28px;padding:4px')}</div>
          </div>
        </div>
        ${wcard('/s · Shorter', 'Make it shorter', L('⌄', 'dim'))}
        ${L('提示：在选中文字开头或结尾加上 /t 即可使用这条指令', 'dim')}`),

      settings: () => wSettings('General', `
        ${wcard('Run at startup', '登录 Windows 后自动启动', wtoggle(true))}
        ${wcard('Auto select', '没选中文字时先全选 (Ctrl + A)', wtoggle(true))}
        ${wcard('Copy result', '结果自动复制到剪贴板', wtoggle(false))}
        ${wcard('Indicator', '光标旁的状态胶囊', combo('Auto  ⌄'))}
        ${wcard('Language', '界面语言', combo('中文  ⌄'))}
        ${wcard('Logs', '打开日志文件夹', L('Open folder ↗', 'wlink', 'margin:0'))}`),

      overlays: () => wDesk(`
        ${wNotepad('left:30px;top:24px;width:520px;height:400px', { ghost: true })}
        ${B('⟳  Translating · 1.2s', '', 'inv float-ind', 'left:60px;top:236px')}
        ${anno('1', 'indicator · 光标旁的胶囊', 'left:60px;top:272px')}
        <div class="float wpalette" style="left:50%;top:36px;transform:translateX(-50%);width:460px">
          <div class="wp-in">${tag('/t')}${L('Search commands or type a prompt', 'dim grow', 'font-size:13px')}</div>
          ${SLASH.slice(0, 3).map(([k, n, , ins], i) => `<div class="pop-item ${i === 1 ? 'on' : ''}">${B('', '', 'ghost ico')}<span class="grow" style="font-size:12px">${k}  ${n}</span>${L(i === 1 ? 'Enter' : ins, 'dim')}</div>`).join('')}
          <div class="wp-res">${L('Result', '', 'font-weight:600')}${para(POLISHED.slice(0, 2))}<div class="row">${spacer}${B('Copy', '', 'ghost outline c', 'width:70px;min-height:26px;padding:3px')}${B('Replace', '', 'inv c', 'width:80px;min-height:26px;padding:3px')}</div></div>
        </div>
        ${anno('2', 'quick pick · Command Palette 式', 'right:40px;top:300px')}
        <div class="toast" style="right:10px;bottom:52px"><i class="appico">T</i><div class="col" style="gap:2px"><b>typo</b>${L('Copied to clipboard', 'dim')}</div></div>
        ${anno('3', 'toast 通知', 'right:40px;bottom:120px')}`),
    },
  }

  // ---------- board rows ----------
  window.ROWS = [
    { id: 'home', no: '01', title: '主页', notes: ['快捷键 refine / quick pick', '统计 · provider', '最近记录'] },
    { id: 'history', no: '02', title: '历史', notes: ['搜索 + 时间筛选', '原文 / 润色对比', '复制 · 删除 · 加载更多'] },
    { id: 'prompts', no: '03', title: '提示词', notes: ['default prompt', 'slash prompts（最多 10 个）', 'key · aliases · instruction'] },
    { id: 'settings', no: '04', title: '设置', notes: ['启动 · 自动全选 · 复制结果', 'indicator / 状态', 'provider · 语言 · 日志'] },
    { id: 'overlays', no: '05', title: '浮层', notes: ['在其他 App 上方显示', 'indicator 状态', 'quick pick + 结果'] },
  ]

  window.VARIANTS = [MacOS, Linux, Windows]
})()
