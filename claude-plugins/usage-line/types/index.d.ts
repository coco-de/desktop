export type Usage = {
  limits: { kind: string; percentUsed: number; resetsAt?: string }[]
  contextPercent: number | null
  usd: number
}

declare module 'claude-code' {
  interface PluginState {
    'usage-line': { usage: Usage | null }
  }
}
