// Single unified full-page renderer (v2) for PC / iPad / iPhone with in-frame annotation pins.
(function () {
  const { pin, notes, ambient, brandLogo, header, frameWrap } = window.TYPO

  function renderHero(v) {
    const isPhone = v === 'iphone'
    const ctaHtml = isPhone
      ? `
        <div class="btn-row mt-12">
          <span class="btn btn-pri btn-full">获取桌面端（macOS · Linux · Windows）</span>
          <span class="btn btn-sec btn-full" style="position:relative">
            ▶ 观看完整视频
            ${pin(2, '双按钮精简 CTA：移动端主按钮引导获取桌面端，次按钮打开有声演示视频（Hero 不重复放 CLI 命令）', { right: true, style: 'top:-8px;right:-6px' })}
          </span>
        </div>
      `
      : `
        <div class="btn-row mt-12">
          <span class="btn btn-pri">↓ 下载 macOS 版</span>
          <span class="btn btn-sec" style="position:relative">
            ▶ 观看完整视频
            ${pin(2, '纯净双按钮 CTA：左主按钮自动识别 OS 一键下载，右 Action Button 点击进入有声剧场播放', { right: true, style: 'top:-8px;right:-8px' })}
          </span>
        </div>
      `

    return `
      <div class="sec-inner center" style="padding-top:${isPhone ? 14 : 20}px;padding-bottom:${isPhone ? 14 : 18}px">
        <div style="display:flex;justify-content:center">
          <span class="pill-badge">
            <span class="live-dot"></span>
            Alpha · 内部测试进行中 · v0.9
            ${pin(1, '极简 Zinc 粒子星云 + 网格呼吸光晕背景（明暗双主题自适应）；全页仅 Hero 保留 1 句副标题', { style: 'top:-8px;left:-10px' })}
          </span>
        </div>

        <h1 class="h1 mt-10">极速 AI 润色，所选即所得</h1>
        <p class="lead mt-6" style="max-width:${isPhone ? '100%' : '460px'};margin-left:auto;margin-right:auto">
          任意应用选中文字，按下全局快捷键，AI 建议原地替换原文。
        </p>

        ${ctaHtml}

        <div class="video-stage">
          <div class="video-stage-inner">
            <div class="stage-bar">
              <span class="stage-dots"><i></i><i></i><i></i></span>
              <span>typo 演示 · 任意应用内润色</span>
              <span>0:48</span>
            </div>
            <div class="stage-mock">
              <div class="stage-selection">“we need ship this feature tomorrow morning asap”</div>
              <div class="stage-capsule">
                <span class="live-dot" style="background:#60a5fa"></span>
                <span>/p 正式化润色中…</span>
                <kbd>⌘⇧X</kbd>
              </div>
            </div>
            <div class="video-hud">
              <span class="muted-pill"><span class="live-dot" style="width:5px;height:5px"></span> 自动循环播放中</span>
              <span class="pause-pill" style="position:relative">
                ⏸ 暂停
                ${pin(3, '沉浸式演示舞台：加载即静音自动循环播放，右下角可「⏸ 暂停 / ▶ 继续」；点击画布或「▶ 观看完整视频」展开有声播放', { right: true, style: 'top:-10px;right:-6px' })}
              </span>
            </div>
          </div>
        </div>
      </div>
    `
  }

  function renderFeatures(v) {
    const isPhone = v === 'iphone'
    return `
      <div class="sec-inner">
        <div class="center">
          <div class="eyebrow">FEATURES</div>
          <h2 class="h2 mt-6">极致简约，为高效而生</h2>
        </div>

        <div class="bento">
          <article class="bcard b-span-7">
            <div>
              <h3>双模式模型驱动</h3>
              <p>开箱即用内置云服务，也可随时接入你自己的自定义模型配置。</p>
            </div>
            <div class="micro-ui">
              <div class="chip-row">
                <span class="chip on">● 内置云服务 · 开箱即用</span>
                <span class="chip">自定义模型 (Custom)</span>
              </div>
            </div>
            ${pin(4, '仅提供两种驱动模式：内置云服务（无需配置）与自定义模型（Custom），不列举第三方模型品牌', { right: true, style: 'top:8px;right:8px' })}
          </article>

          <article class="bcard b-span-5">
            <div>
              <h3>全局快捷键</h3>
              <p>任意编辑器、聊天框或浏览器内瞬间唤醒，支持 Wayland 自定义。</p>
            </div>
            <div class="micro-ui" style="display:flex;align-items:center;justify-content:space-between">
              <span class="kbd-cap"><kbd>⌘</kbd><kbd>⇧</kbd><kbd>X</kbd></span>
              <span style="color:var(--t-muted)">任意应用唤起</span>
            </div>
          </article>

          <article class="bcard b-span-5">
            <div>
              <h3>原生丝滑粘贴</h3>
              <p>智能剪贴板替换方案，无缝兼容主流应用与中文输入法。</p>
            </div>
            <div class="micro-ui">
              <div style="color:var(--t-subtle);text-decoration:line-through;font-size:9.5px">pls fix this bug fast</div>
              <div style="color:var(--t-fg);font-weight:600;margin-top:2px">Could you prioritize fixing this issue?</div>
            </div>
          </article>

          <article class="bcard b-span-7">
            <div>
              <h3>灵动可定制 · 5 组斜杠指令</h3>
              <p>通过系统提示词与自定义斜杠指令，一键切换正式化、翻译或精简语气。</p>
            </div>
            <div class="micro-ui">
              <div class="chip-row">
                <span class="chip on">/p 正式化</span>
                <span class="chip">/jp 日语翻译</span>
                <span class="chip">/fix 纠错</span>
                ${isPhone ? '' : '<span class="chip">/s 精简</span><span class="chip">/en 英文</span>'}
              </div>
            </div>
          </article>
        </div>
      </div>
    `
  }

  function renderDownload(v) {
    const isPhone = v === 'iphone'
    const cards = [
      {
        os: 'macOS',
        ver: 'v0.9.4',
        desc: '原生 SwiftUI · Apple Silicon & Intel',
        cta: '下载 .dmg',
        featured: !isPhone,
      },
      {
        os: 'Linux',
        ver: 'v0.9.4',
        desc: 'Qt 6 typo-gui + typo-cli · Wayland / X11',
        cta: '安装指南',
        featured: false,
      },
      {
        os: 'Windows',
        ver: 'v0.9.4',
        desc: 'Windows 10/11 安装包 + CLI',
        cta: '下载 .exe',
        featured: false,
      },
    ]

    return `
      <div class="sec-inner">
        <div class="center">
          <div class="eyebrow">DOWNLOAD</div>
          <h2 class="h2 mt-6">全平台下载与 CLI 安装</h2>
        </div>

        <div class="dl-hub-head">
          <div class="seg" style="position:relative">
            <span class="seg-item on">桌面应用</span>
            <span class="seg-item">CLI 命令行</span>
            ${pin(5, '精简单行 Tab（「桌面应用」⇄「CLI 命令行」）修复移动端换行；切至 CLI 原位展示 curl / brew / irm 一键安装', { right: true, style: 'top:-9px;right:-10px' })}
          </div>
        </div>

        <div class="dl-grid">
          ${cards.map(c => `
            <div class="dl-card ${c.featured ? 'featured' : ''}">
              <div style="min-width:0">
                <div class="dl-os">
                  <strong>${c.os}</strong>
                  <span class="dl-ver">${c.featured ? '当前 · ' : ''}${c.ver}</span>
                </div>
                <p class="dl-meta mt-6">${c.desc}</p>
              </div>
              <span class="btn ${c.featured ? 'btn-pri' : 'btn-sec'}" style="height:28px;font-size:10.5px;${isPhone ? 'flex:none' : 'width:100%'}">${isPhone ? '详情 →' : c.cta}</span>
            </div>
          `).join('')}
        </div>

        <div class="dl-hub-foot">
          <span>${isPhone ? '支持 <code>curl</code> · <code>brew</code> · <code>irm</code>' : '终端安装请切换至「CLI 命令行」，支持 <code>curl</code> · <code>brew</code> · <code>irm</code>'}</span>
          <span style="white-space:nowrap">发布历史 →</span>
        </div>
      </div>
    `
  }

  function renderTestimonials(v) {
    const isPhone = v === 'iphone'
    const items = [
      {
        quote: '我目前每天都在用 typo 来打磨英文语法和邮件表达，几乎感受不到它的存在，我想把它分享给更多人。',
        name: 'Yuler',
        role: 'typo 开发者',
        init: 'Y',
      },
      {
        quote: '我正在学习日语，选中句子用 /jp 一键对照润色，对想在真实场景学外语的人太有帮助了。',
        name: 'JianWu',
        role: '联合创始人',
        init: 'J',
      },
      {
        quote: '很赞的工具，快捷键唤起直接原地替换，完全不用在浏览器和编辑器之间来回复制粘贴。',
        name: 'GongHui',
        role: '联合创始人',
        init: 'G',
      },
    ]

    if (isPhone) {
      return `
        <div class="sec-inner">
          <div class="center">
            <div class="eyebrow">TESTIMONIALS</div>
            <h2 class="h2 mt-6">来自真实用户的声音</h2>
          </div>

          <div class="testi-grid" style="position:relative">
            ${items.map((it, idx) => `
              <article class="tcard">
                <p class="tcard-q">“${it.quote}”</p>
                <div class="tcard-author">
                  <span class="avatar">${it.init}</span>
                  <div>
                    <div class="tcard-name">${it.name}</div>
                    <div class="tcard-role">${it.role}</div>
                  </div>
                </div>
                ${idx === 0 ? pin(6, 'iPhone 端保持横向 Snap 滑动卡片（露出一角 + 分页点），严控页长', { right: true, style: 'top:8px;right:8px' }) : ''}
              </article>
            `).join('')}
          </div>

          <div class="carousel-dots"><i class="on"></i><i></i><i></i></div>
        </div>
      `
    }

    return `
      <div class="sec-inner">
        <div class="center">
          <div class="eyebrow">TESTIMONIALS</div>
          <h2 class="h2 mt-6">来自真实用户的声音</h2>
        </div>

        <div class="testi-spot">
          <div class="spot-mark">“</div>
          <p class="spot-quote">${items[0].quote}</p>
          <div class="spot-authors" style="position:relative">
            ${items.map((it, idx) => `
              <div class="spot-author ${idx === 0 ? 'on' : ''}">
                <span class="avatar">${it.init}</span>
                <div>
                  <div class="tcard-name">${it.name}</div>
                  <div class="tcard-role">${it.role}</div>
                </div>
              </div>
            `).join('')}
            ${pin(6, 'PC 与 iPad 升级为无框大字引言聚焦 + 下方 3 位作者头像切换条（支持点击与自动轮播），彻底摆脱小卡片拥挤感', { right: true, style: 'top:-8px;right:-10px' })}
          </div>
        </div>
      </div>
    `
  }

  function renderFooter(v) {
    const isPhone = v === 'iphone'
    return `
      <footer class="site-ftr">
        <div class="ftr-grid">
          <div class="ftr-col ftr-brand-col">
            ${brandLogo()}
            <p class="lead mt-6" style="font-size:10.5px;max-width:240px">
              极简、原生、CLI 驱动的跨平台 AI 文本润色工具。
            </p>
            <div class="mt-10" style="display:inline-flex;align-items:center;gap:6px;font-size:10px;color:var(--t-muted)">
              <span class="live-dot"></span>
              <span>v0.9.4 · 持续迭代</span>
            </div>
          </div>

          <div class="ftr-col">
            <h4>产品</h4>
            <ul>
              <li>下载中心</li>
              <li>发布历史</li>
              <li>CLI 命令行</li>
              <li>Omarchy 插件</li>
            </ul>
          </div>

          <div class="ftr-col">
            <h4>资源</h4>
            <ul>
              <li>快速上手文档</li>
              <li>博客与日志</li>
              <li>GitHub 仓库 ↗</li>
              <li>问题反馈 ↗</li>
            </ul>
          </div>

          <div class="ftr-col" style="position:relative">
            <h4>法律与协议</h4>
            <ul>
              <li>隐私政策</li>
              <li>服务条款</li>
              <li>开源许可 (MIT)</li>
              <li>安全说明</li>
            </ul>
            ${pin(7, '标准 4 列营销页 Footer：同步真实 Logo，补全隐私政策 / 服务条款 / MIT 开源许可 / 安全说明', { right: true, style: 'top:-8px;right:-4px' })}
          </div>
        </div>

        <div class="ftr-bottom">
          <span>© 2026 typo. All rights reserved.</span>
          <div style="display:flex;align-items:center;gap:10px">
            <span>中文 / EN / 日本語</span>
            <span>·</span>
            <span>◐ ${isPhone ? '主题' : '浅色 / 深色模式'}</span>
          </div>
        </div>
      </footer>
    `
  }

  window.SCREENS.home = function (v) {
    const isPhone = v === 'iphone'
    const body = `
      <div class="page">
        ${ambient(isPhone)}
        ${header(v, false)}
        <div class="ov-sec">${renderHero(v)}</div>
        <div class="ov-sec">${renderFeatures(v)}</div>
        <div class="ov-sec">${renderDownload(v)}</div>
        <div class="ov-sec">${renderTestimonials(v)}</div>
        <div class="ov-sec" style="margin-top:auto">${renderFooter(v)}</div>
      </div>
    `

    const noteItems = [
      '顶栏同步真实 Typo 矢量 Logo（明暗切换），导航右对齐不居中；全页仅 Hero 保留 1 句副标题',
      isPhone
        ? 'Hero CTA（iPhone）：主按钮引导「获取桌面端」，次按钮「▶ 观看完整视频」'
        : 'Hero CTA：左主下载按钮 + 右「▶ 观看完整视频」Action Button',
      'Hero 视频舞台：加载即静音自动循环播放，右下角提供「⏸ 暂停 / ▶ 继续」控件',
      'Features：多模型卡片仅提供「内置云服务」与「自定义模型 (Custom)」两种模式',
      'Download：单行 Tab（「桌面应用」⇄「CLI 命令行」）修复移动端换行，消除命令行重复',
      isPhone
        ? 'Testimonials（iPhone）：横向 Snap 滑动卡片 + 分页点'
        : 'Testimonials（PC / iPad）：无框大字引言聚焦 + 下方 3 位作者头像切换条',
      'Footer：标准 4 列营销结构（品牌 + 产品 + 资源 + 法律与协议），含隐私政策/服务条款/MIT 许可',
    ]

    return frameWrap(v, body, { cls: 'tall' }) + notes(noteItems)
  }
})()
