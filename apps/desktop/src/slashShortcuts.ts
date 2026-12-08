import { register, unregister } from '@tauri-apps/plugin-global-shortcut'
import { invoke } from '@tauri-apps/api/core'
import { WebviewWindow } from '@tauri-apps/api/webviewWindow'
import { logger } from '@/logger'
import type { SlashPrompt } from '@/stores/settings'

export interface SlashPromptShortcut {
  promptId?: string
  key: string
  shortcut: string
  value: string
}

let registeredSlashPromptsShortcuts: Map<string, string> = new Map() // shortcut -> prompt key

/**
 * Register a slash prompt shortcut
 */
async function registerSlashPromptShortcut(slashPrompt: SlashPromptShortcut): Promise<boolean> {
  if (!slashPrompt.shortcut || !slashPrompt.shortcut.trim()) {
    return false
  }

  const shortcut = slashPrompt.shortcut.trim()
  
  try {
    const handler = () => {
      logger.info('slashShortcut', `Slash prompt shortcut triggered: ${shortcut} -> ${slashPrompt.key}`)
      onSlashPromptShortcut(slashPrompt)
    }

    await register(shortcut, (event) => {
      if (event.state === 'Released') {
        handler()
      }
    })
    
    registeredSlashPromptsShortcuts.set(shortcut, slashPrompt.key)
    logger.info('slashShortcut', `Registered slash prompt shortcut: ${shortcut} -> ${slashPrompt.key}`)
    return true
  } catch (error) {
    logger.error('slashShortcut', `Failed to register slash prompt shortcut ${shortcut}:`, error)
    return false
  }
}

/**
 * Handle slash prompt shortcut press
 */
async function onSlashPromptShortcut(slashPrompt: SlashPromptShortcut) {
  logger.info('slashShortcut', 'onSlashPromptShortcut', slashPrompt)
  
  const selectedText = (await invoke('get_selected_text')) as string
  let payload: { text: string, mode: string, slashPromptKey: string, slashPromptValue: string } | null = null

  if (selectedText) {
    payload = { 
      text: selectedText, 
      mode: 'selected',
      slashPromptKey: slashPrompt.key,
      slashPromptValue: slashPrompt.value
    }
  } else {
    // Try autoselect if enabled
    const { get } = await import('./stores/settings')
    if (await get('autoselect')) {
      await invoke('keyboard_select_all')
      const autoSelectedText = (await invoke('get_selected_text')) as string
      if (autoSelectedText) {
        payload = { 
          text: autoSelectedText, 
          mode: 'autoselect',
          slashPromptKey: slashPrompt.key,
          slashPromptValue: slashPrompt.value
        }
      }
    }
  }

  const hideIndicator = await (await import('./stores/settings')).get('hide_indicator')
  if (!hideIndicator) {
    await invoke('open_indicator_window')
  }

  const indicatorWindow = await WebviewWindow.getByLabel('indicator')
  if (indicatorWindow) {
    if (payload) {
      await invoke('set_pending_selection_input', { 
        payload: {
          text: payload.text,
          mode: payload.mode,
          slashPromptKey: payload.slashPromptKey,
          slashPromptValue: payload.slashPromptValue
        }
      })
      logger.info('slashShortcut', 'Emit slash-prompt-input to indicator', payload)
      await indicatorWindow.emit('slash-prompt-input', payload)
    } else if (!hideIndicator) {
      // Just show the indicator if no text selected
      await indicatorWindow.show()
    }
  }
}

/**
 * Unregister a specific slash prompt shortcut
 */
export async function unregisterSlashPromptShortcut(shortcut: string): Promise<boolean> {
  if (!shortcut || !registeredSlashPromptsShortcuts.has(shortcut)) {
    return false
  }

  try {
    await unregister(shortcut)
    registeredSlashPromptsShortcuts.delete(shortcut)
    logger.info('slashShortcut', `Unregistered slash prompt shortcut: ${shortcut}`)
    return true
  } catch (error) {
    logger.error('slashShortcut', `Failed to unregister slash prompt shortcut ${shortcut}:`, error)
    return false
  }
}

/**
 * Unregister all slash prompt shortcuts
 */
export async function unregisterAllSlashPromptShortcuts(): Promise<void> {
  for (const shortcut of registeredSlashPromptsShortcuts.keys()) {
    try {
      await unregister(shortcut)
    } catch (error) {
      logger.error('slashShortcut', `Failed to unregister slash prompt shortcut ${shortcut}:`, error)
    }
  }
  registeredSlashPromptsShortcuts.clear()
  logger.info('slashShortcut', 'Unregistered all slash prompt shortcuts')
}

/**
 * Setup slash prompt shortcuts from a list of slash prompts
 */
export async function setupSlashPromptShortcuts(slashPrompts: SlashPrompt[]): Promise<void> {
  // First unregister all existing slash prompt shortcuts
  await unregisterAllSlashPromptShortcuts()

  // Register new shortcuts
  for (const prompt of slashPrompts) {
    if (prompt.shortcut && prompt.shortcut.trim() && prompt.key && prompt.value) {
      await registerSlashPromptShortcut({
        promptId: prompt.id,
        key: prompt.key,
        shortcut: prompt.shortcut,
        value: prompt.value
      })
    }
  }

  logger.info('slashShortcut', `Setup ${registeredSlashPromptsShortcuts.size} slash prompt shortcuts`)
}

/**
 * Get all registered slash prompt shortcuts
 */
export function getRegisteredSlashPromptShortcuts(): Map<string, string> {
  return new Map(registeredSlashPromptsShortcuts)
}