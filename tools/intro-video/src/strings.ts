export type IntroLocale = 'en' | 'zh' | 'jp'

export interface IntroCopy {
  hook: [string, string]
  hookAccent: string[]
  select: string
  selectAccent: string[]
  refined: string
  refinedAccent: string[]
  slash: string
  slashAccent: string[]
  models: string
  modelsAccent: string[]
  name: string
  tagline: string
  url: string
  repo: string
  spoken: string
  keys: string[]
  mailTitle: string
  mailToLabel: string
  mailTo: string
  mailSubjectLabel: string
  mailSubject: string
  greeting: string
  draft: string
  polished: string
  signature: string
  noteTitle: string
  commands: Array<{ name: string, label: string, input: string, output: string }>
  providers: Array<{ badge: string, name: string, note: string }>
}

export const copies: Record<IntroLocale, IntroCopy> = {
  zh: {
    hook: ['写作很难。', '润色不该难。'],
    hookAccent: ['润色'],
    select: '选中文字，按下 ⌘⇧X。',
    selectAccent: ['⌘⇧X'],
    refined: '原地替换，一步到位。',
    refinedAccent: ['原地替换'],
    slash: '斜杠命令，随心定制。',
    slashAccent: ['斜杠命令'],
    models: '内置云服务，也支持自定义模型。',
    modelsAccent: ['自定义模型'],
    name: 'typo',
    tagline: '极速 AI 润色，任意应用可用。',
    url: 'typo.yuler.cc',
    repo: 'github.com/yuler/typo',
    spoken: '选中任意文字，按下快捷键，typo 帮你一键润色。',
    keys: ['⌘', '⇧', 'X'],
    mailTitle: '新邮件',
    mailToLabel: '收件人：',
    mailTo: 'team@acme.com',
    mailSubjectLabel: '主题：',
    mailSubject: '发布进度',
    greeting: '各位好，',
    draft: '那个，我觉得我们上周就因该发布了，但是测试一直再报错，所以拖到现在',
    polished: '我们原计划上周发布，但由于测试持续报错，进度推迟到了现在。',
    signature: '—— Yu',
    noteTitle: '备忘录',
    commands: [
      { name: 'translate', label: '翻译', input: '/translate 明天下午三点开会，别迟到。', output: 'Meeting at 3 PM tomorrow — please don\'t be late.' },
      { name: 'formal', label: '正式', input: '/formal 文件赶紧发我一下', output: '麻烦您方便时尽快将文件发送给我，谢谢。' },
      { name: 'shorter', label: '精简', input: '/shorter 我就是想简单跟进一下，看看你有没有时间看一下上次说的那个方案', output: '上次的方案看了吗？' },
    ],
    providers: [
      { badge: '☁', name: '内置云服务', note: '开箱即用 · 无需配置' },
      { badge: '⚙', name: '自定义模型', note: 'Custom · 自由接入' },
    ],
  },
  en: {
    hook: ['Writing is hard.', 'Refining shouldn\'t be.'],
    hookAccent: ['Refining'],
    select: 'Select text, press ⌘⇧X.',
    selectAccent: ['⌘⇧X'],
    refined: 'Replaced in place, instantly.',
    refinedAccent: ['in place'],
    slash: 'Slash commands, tailored to you.',
    slashAccent: ['Slash commands'],
    models: 'Built-in cloud, or bring your own model.',
    modelsAccent: ['your own model'],
    name: 'typo',
    tagline: 'Instant AI text refinement in any app.',
    url: 'typo.yuler.cc',
    repo: 'github.com/yuler/typo',
    spoken: 'Select any text, press a shortcut, and typo refines it in place.',
    keys: ['⌘', '⇧', 'X'],
    mailTitle: 'New Message',
    mailToLabel: 'To:',
    mailTo: 'team@acme.com',
    mailSubjectLabel: 'Subject:',
    mailSubject: 'Release update',
    greeting: 'Hi team,',
    draft: 'hey i think we should have shipped last week already but tests kept failing so its delayed till now',
    polished: 'We originally planned to ship last week, but persistent test failures have delayed the release until now.',
    signature: '— Yu',
    noteTitle: 'Notes',
    commands: [
      { name: 'translate', label: 'Translate', input: '/translate Meeting at 3 PM tomorrow, don\'t be late.', output: '明日の午後3時から会議です。遅れないでください。' },
      { name: 'formal', label: 'Formal', input: '/formal send me the file asap', output: 'Could you please send over the file at your earliest convenience?' },
      { name: 'shorter', label: 'Shorter', input: '/shorter Just wanted to quickly follow up and see if you had a chance to look at the proposal', output: 'Have you reviewed the proposal?' },
    ],
    providers: [
      { badge: '☁', name: 'Built-in Cloud', note: 'Ready out of the box' },
      { badge: '⚙', name: 'Custom Model', note: 'Bring your own config' },
    ],
  },
  jp: {
    hook: ['書くことは難しい。', '校正は簡単であるべき。'],
    hookAccent: ['校正'],
    select: 'テキストを選択して ⌘⇧X。',
    selectAccent: ['⌘⇧X'],
    refined: 'その場で置き換え、一瞬で完了。',
    refinedAccent: ['その場で置き換え'],
    slash: 'スラッシュコマンドで自在に調整。',
    slashAccent: ['スラッシュコマンド'],
    models: 'クラウド内蔵、カスタムモデルにも対応。',
    modelsAccent: ['カスタムモデル'],
    name: 'typo',
    tagline: 'どのアプリでも、瞬時に AI 校正。',
    url: 'typo.yuler.cc',
    repo: 'github.com/yuler/typo',
    spoken: 'テキストを選択してショートカットを押すだけで、typo がその場で校正します。',
    keys: ['⌘', '⇧', 'X'],
    mailTitle: '新規メール',
    mailToLabel: '宛先：',
    mailTo: 'team@acme.com',
    mailSubjectLabel: '件名：',
    mailSubject: 'リリース進捗',
    greeting: 'お疲れ様です。',
    draft: '先週リリースする予定だったんですが、テストがずっとエラーになっていて今まで遅れてます',
    polished: '当初は先週リリースを予定しておりましたが、テストエラーが継続したため現在まで遅延しております。',
    signature: '—— Yu',
    noteTitle: 'メモ',
    commands: [
      { name: 'translate', label: '翻訳', input: '/translate 明日の午後3時から会議です。遅れないでください。', output: 'Meeting at 3 PM tomorrow — please don\'t be late.' },
      { name: 'formal', label: '丁寧化', input: '/formal 資料すぐ送って', output: 'お手数ですが、資料をお送りいただけますでしょうか。' },
      { name: 'shorter', label: '要約', input: '/shorter 先日お送りした企画書について、ご確認いただけましたでしょうかと少し確認したく', output: '先日の企画書はご確認いただけましたか？' },
    ],
    providers: [
      { badge: '☁', name: '内蔵クラウド', note: '設定不要・すぐ使える' },
      { badge: '⚙', name: 'カスタムモデル', note: 'Custom・自由に連携' },
    ],
  },
}

export function getIntroCopy(locale?: string): IntroCopy {
  if (locale === 'en' || locale === 'zh' || locale === 'jp')
    return copies[locale]
  return copies.zh
}

export const copy = copies.zh
