import type { QuickPickRow } from './devices/QuickPick'
import type { TrayRecentItem } from './devices/TrayPopover'

export type IntroLocale = 'en' | 'zh' | 'jp'

export interface IntroCopy {
  hook: [string, string]
  hookAccent: string[]
  select: string
  selectAccent: string[]
  refined: string
  refinedAccent: string[]
  processingLabel: string
  doneLabel: string
  quickPickHeadline: string
  quickPickAccent: string[]
  quickPickPlaceholder: string
  quickPickQuery: string
  quickPickSource: string
  quickPickFooter: string
  quickPickRows: QuickPickRow[]
  quickPickDraft: string
  quickPickDoneLabel: string
  quickPickResultTitle: string
  quickPickResult: string
  quickPickReplace: string
  quickPickCopy: string
  quickPickDiscard: string
  trayHeadline: string
  trayAccent: string[]
  trayReady: string
  trayProvider: string
  trayRefineLabel: string
  trayQuickPickLabel: string
  trayStats: Array<{ value: string, label: string }>
  trayRecentTitle: string
  trayRecent: TrayRecentItem[]
  trayFooter: Array<{ label: string, shortcut: string }>
  name: string
  tagline: string
  url: string
  repo: string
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
}

export const copies: Record<IntroLocale, IntroCopy> = {
  zh: {
    hook: ['写作很难。', '润色不该难。'],
    hookAccent: ['润色'],
    select: '选中文字，按下 ⇧⌘X。',
    selectAccent: ['⇧⌘X'],
    refined: '原地替换，一步到位。',
    refinedAccent: ['原地替换'],
    processingLabel: '处理中',
    doneLabel: '已原地回填',
    quickPickHeadline: '⇧⌘/ 唤起 Quick Pick，随问随答。',
    quickPickAccent: ['Quick Pick'],
    quickPickPlaceholder: 'Type a prompt or /key...',
    quickPickQuery: '翻译并通俗解释这句话',
    quickPickSource: 'Safari · 1 lines',
    quickPickFooter: '↑↓ choose · ↵ run · esc close',
    quickPickRows: [
      { badge: '›', description: '直接运行「翻译并通俗解释这句话」', isDefault: true },
      { badge: 'default', description: '默认润色提示词', isDefault: true },
      { badge: '/email', description: '把草稿整理成专业、礼貌的商务邮件…', alias: '/mail' },
      { badge: '/replay', description: '针对选中的消息生成简短精炼回复…', alias: '/r' },
    ],
    quickPickDraft: 'The queue worker guarantees idempotency across distributed retries.',
    quickPickDoneLabel: '结果已就绪',
    quickPickResultTitle: '翻译与解释',
    quickPickResult: '「队列工作器在分布式重试中保证幂等性」—— 即使网络波动导致请求被重复发送，操作也只会生效一次。',
    quickPickReplace: '替换',
    quickPickCopy: '复制',
    quickPickDiscard: '关闭',
    trayHeadline: '驻留 macOS 菜单栏，随时待命。',
    trayAccent: ['菜单栏'],
    trayReady: 'Ready',
    trayProvider: 'Typo Cloud',
    trayRefineLabel: 'refine',
    trayQuickPickLabel: 'quick pick',
    trayStats: [
      { value: '700', label: 'polished' },
      { value: '12', label: 'today' },
      { value: '10/10', label: 'prompts' },
    ],
    trayRecentTitle: 'RECENT',
    trayRecent: [
      { badge: 'default', text: 'However, I remember that some...', time: '1:46', isDefault: true },
      { badge: '/zh', text: '嘿，Tibo！严重的开发者错失恐惧...', time: '17:17' },
      { badge: 'default', text: 'We have submitted the signed...', time: '15:46', isDefault: true },
    ],
    trayFooter: [
      { label: 'History', shortcut: '⌘Y' },
      { label: 'Settings', shortcut: '⌘,' },
      { label: 'Quit', shortcut: '⌘Q' },
    ],
    name: 'typo',
    tagline: '极速 AI 润色，原生融入 macOS。',
    url: 'typo.yuler.cc',
    repo: 'github.com/yuler/typo',
    keys: ['⇧', '⌘', 'X'],
    mailTitle: '新邮件',
    mailToLabel: '收件人：',
    mailTo: 'team@acme.com',
    mailSubjectLabel: '主题：',
    mailSubject: '发布进度',
    greeting: '各位好，',
    draft: '那个，我觉得我们上周就因该发布了，但是测试一直再报错，所以拖到现在',
    polished: '我们原计划上周发布，但由于测试持续报错，进度推迟到了现在。',
    signature: '—— Yu',
  },
  en: {
    hook: ['Writing is hard.', 'Refining shouldn\'t be.'],
    hookAccent: ['Refining'],
    select: 'Select text, press ⇧⌘X.',
    selectAccent: ['⇧⌘X'],
    refined: 'Replaced in place, instantly.',
    refinedAccent: ['in place'],
    processingLabel: 'Processing',
    doneLabel: 'Replaced in place',
    quickPickHeadline: 'Press ⇧⌘/ for Quick Pick — ask anything.',
    quickPickAccent: ['Quick Pick'],
    quickPickPlaceholder: 'Type a prompt or /key...',
    quickPickQuery: 'Explain this phrase simply',
    quickPickSource: 'Safari · 1 lines',
    quickPickFooter: '↑↓ choose · ↵ run · esc close',
    quickPickRows: [
      { badge: '›', description: 'Run “Explain this phrase simply” as a prompt', isDefault: true },
      { badge: 'default', description: 'Default refinement prompt', isDefault: true },
      { badge: '/email', description: 'Rewrite rough notes into a polished email…', alias: '/mail' },
      { badge: '/replay', description: 'Draft a concise, direct reply…', alias: '/r' },
    ],
    quickPickDraft: 'The queue worker guarantees idempotency across distributed retries.',
    quickPickDoneLabel: 'Result ready',
    quickPickResultTitle: 'Plain-English explanation',
    quickPickResult: 'Even if a request is retried multiple times across servers, the operation only takes effect once—preventing duplicate writes.',
    quickPickReplace: 'replace',
    quickPickCopy: 'copy',
    quickPickDiscard: 'discard',
    trayHeadline: 'Lives in your macOS menu bar, always ready.',
    trayAccent: ['menu bar'],
    trayReady: 'Ready',
    trayProvider: 'Typo Cloud',
    trayRefineLabel: 'refine',
    trayQuickPickLabel: 'quick pick',
    trayStats: [
      { value: '700', label: 'polished' },
      { value: '12', label: 'today' },
      { value: '10/10', label: 'prompts' },
    ],
    trayRecentTitle: 'RECENT',
    trayRecent: [
      { badge: 'default', text: 'However, I remember that some...', time: '1:46', isDefault: true },
      { badge: '/zh', text: 'Hey Tibo! Serious developer FOMO...', time: '17:17' },
      { badge: 'default', text: 'We have submitted the signed...', time: '15:46', isDefault: true },
    ],
    trayFooter: [
      { label: 'History', shortcut: '⌘Y' },
      { label: 'Settings', shortcut: '⌘,' },
      { label: 'Quit', shortcut: '⌘Q' },
    ],
    name: 'typo',
    tagline: 'Instant AI text refinement, native to macOS.',
    url: 'typo.yuler.cc',
    repo: 'github.com/yuler/typo',
    keys: ['⇧', '⌘', 'X'],
    mailTitle: 'New Message',
    mailToLabel: 'To:',
    mailTo: 'team@acme.com',
    mailSubjectLabel: 'Subject:',
    mailSubject: 'Release update',
    greeting: 'Hi team,',
    draft: 'hey i think we should have shipped last week already but tests kept failing so its delayed till now',
    polished: 'We originally planned to ship last week, but persistent test failures have delayed the release until now.',
    signature: '— Yu',
  },
  jp: {
    hook: ['書くことは難しい。', '校正は簡単であるべき。'],
    hookAccent: ['校正'],
    select: 'テキストを選択して ⇧⌘X。',
    selectAccent: ['⇧⌘X'],
    refined: 'その場で置き換え、一瞬で完了。',
    refinedAccent: ['その場で置き換え'],
    processingLabel: '処理中',
    doneLabel: 'その場置換完了',
    quickPickHeadline: '⇧⌘/ で Quick Pick を開き、自由に質問。',
    quickPickAccent: ['Quick Pick'],
    quickPickPlaceholder: 'Type a prompt or /key...',
    quickPickQuery: '日本語でわかりやすく解説して',
    quickPickSource: 'Safari · 1 lines',
    quickPickFooter: '↑↓ choose · ↵ run · esc close',
    quickPickRows: [
      { badge: '›', description: '「日本語でわかりやすく解説して」を実行', isDefault: true },
      { badge: 'default', description: 'デフォルト校正プロンプト', isDefault: true },
      { badge: '/email', description: 'メモ書きを丁寧なビジネスメールに整形…', alias: '/mail' },
      { badge: '/replay', description: 'メッセージへの簡潔な返信を作成…', alias: '/r' },
    ],
    quickPickDraft: 'The queue worker guarantees idempotency across distributed retries.',
    quickPickDoneLabel: '結果を表示',
    quickPickResultTitle: '翻訳と解説',
    quickPickResult: '「分散リトライにおける冪等性を保証」—— 通信エラーで複数回再送されても、処理は1回分だけ適用されます。',
    quickPickReplace: '置換',
    quickPickCopy: 'コピー',
    quickPickDiscard: '閉じる',
    trayHeadline: 'macOS メニューバーに常駐し、いつでも起動。',
    trayAccent: ['メニューバー'],
    trayReady: 'Ready',
    trayProvider: 'Typo Cloud',
    trayRefineLabel: 'refine',
    trayQuickPickLabel: 'quick pick',
    trayStats: [
      { value: '700', label: 'polished' },
      { value: '12', label: 'today' },
      { value: '10/10', label: 'prompts' },
    ],
    trayRecentTitle: 'RECENT',
    trayRecent: [
      { badge: 'default', text: 'However, I remember that some...', time: '1:46', isDefault: true },
      { badge: '/zh', text: 'Tiboさん、開発者のFOMOについて...', time: '17:17' },
      { badge: 'default', text: 'We have submitted the signed...', time: '15:46', isDefault: true },
    ],
    trayFooter: [
      { label: 'History', shortcut: '⌘Y' },
      { label: 'Settings', shortcut: '⌘,' },
      { label: 'Quit', shortcut: '⌘Q' },
    ],
    name: 'typo',
    tagline: 'macOS ネイティブ、瞬時の AI 校正。',
    url: 'typo.yuler.cc',
    repo: 'github.com/yuler/typo',
    keys: ['⇧', '⌘', 'X'],
    mailTitle: '新規メール',
    mailToLabel: '宛先：',
    mailTo: 'team@acme.com',
    mailSubjectLabel: '件名：',
    mailSubject: 'リリース進捗',
    greeting: 'お疲れ様です。',
    draft: '先週リリースする予定だったんですが、テストがずっとエラーになっていて今まで遅れてます',
    polished: '当初は先週リリースを予定しておりましたが、テストエラーが継続したため現在まで遅延しております。',
    signature: '—— Yu',
  },
}

export function getIntroCopy(locale?: string): IntroCopy {
  if (locale === 'en' || locale === 'zh' || locale === 'jp')
    return copies[locale]
  return copies.zh
}

export const copy = copies.zh
