export { cn } from 'cn'

export function avatarInitial(name?: string | null): string {
  const first = Array.from((name ?? '').trim())[0]
  return first ? first.toUpperCase() : '?'
}
