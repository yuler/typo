// Layout board manifest (v1) for typo.yuler.cc Homepage Redesign
// 1 Row (Full Homepage) × 3 Columns (PC / iPad / iPhone), with core decisions pinned directly on each page.
(function () {
  window.ROWS = [
    {
      id: 'home',
      no: '01',
      title: '首页完整设计（三端对照）',
      notes: [
        '同步真实 Typo 矢量 Logo，顶栏导航右对齐不居中；仅 Hero 保留副标题，其余区块极简去噪',
        '多模型仅提供「内置云服务 + 自定义模型 (Custom)」；Download 单行 Tab 切换修复移动端换行',
        'PC / iPad 用户评价升级为无框大字引言 + 3 头像切换条，iPhone 保持横滑卡片',
      ],
    },
  ]

  window.VARIANTS = [
    {
      name: 'A · PC 桌面端',
      concept: '居中焦点式宽屏排布：纯净双 CTA + 自动播放视频舞台 + 错落 Bento + 双模式安装中心。',
      traits: [
        'Hero 只留「↓ 下载 macOS 版」+「▶ 观看完整视频」与自动循环舞台（带暂停键）',
        '7:5 + 5:7 错落 Bento、3 平台双模式下载中心、3 列评价与 4 列协议 Footer',
        '严格遵循 DESIGN.md Zinc 高对比体系与粒子星云背景',
      ],
      cls: 'v-pc',
      meta: 'Desktop · 1440px',
      screens: { home: () => window.SCREENS.home('pc') },
    },
    {
      name: 'B · iPad 平板端',
      concept: '平衡双列特性与对称 3 列评价，桌面下载与视频交互体验完整延续。',
      traits: [
        'Hero 与 PC 保持一致的双按钮 + 自动播放带暂停舞台',
        'Testimonials 升级为 3 列紧凑等宽卡片，消除 2+1 失衡感',
        'Features 2 列 Bento，Footer 自动折为 2×2 分组',
      ],
      cls: 'v-ipad',
      meta: 'iPad · 768×1024',
      screens: { home: () => window.SCREENS.home('ipad') },
    },
    {
      name: 'C · iPhone 移动端',
      concept: '贴合桌面工具的移动端访问语境：引导获取桌面端 + 观看视频，横滑评价严控页长。',
      traits: [
        'Hero 主按钮明确「获取桌面端」，次按钮「▶ 观看完整视频」，舞台默认自动播放可暂停',
        'Download 切换为横排紧凑平台卡 + 顶部桌面/CLI 模式切换',
        'Testimonials 横向 Snap 滑动 + 分页点，Footer 折为 2 列分组',
      ],
      cls: 'v-iphone',
      meta: 'iPhone · 390×844',
      screens: { home: () => window.SCREENS.home('iphone') },
    },
  ]
})()
