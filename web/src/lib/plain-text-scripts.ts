/** Public scripts that should render as text/plain instead of downloading. */
export const PLAIN_TEXT_SCRIPT_RE = /\.(?:sh|bash|zsh|ps1)$/i

export function isPlainTextScriptPath(pathname: string): boolean {
  return PLAIN_TEXT_SCRIPT_RE.test(pathname)
}
