import { atom, read, update } from 'claude-code'
import type { Register, SessionContextUsage, SessionCost, SessionRateLimit } from 'claude-code'

import type { Usage } from '../types'

const usage = atom({ plugin: 'usage-line', key: 'usage' } as const, null)

const LABELS: Record<string, string> = {
  five_hour: '5시간',
  seven_day: '주간',
  spend_limit: '지출 한도',
}
const BAR_CELLS = 10
// Below this many columns the bars and reset times are left out.
const WIDE = 90

const snapshot = (m: {
  context: SessionContextUsage
  rateLimits: SessionRateLimit[]
  cost?: SessionCost
}): Usage => ({
  limits: m.rateLimits,
  contextPercent: m.context.percent ?? null,
  usd: m.cost?.usd ?? 0,
})

const pad = (n: number) => String(n).padStart(2, '0')

const resetText = (kind: string, iso?: string) => {
  const at = new Date(iso ?? NaN)
  if (Number.isNaN(at.getTime())) return ''
  const time = `${pad(at.getHours())}:${pad(at.getMinutes())}`
  const day = kind === 'five_hour' ? '' : `${at.getMonth() + 1}/${at.getDate()} `
  return ` ${day}${time} 초기화`
}

const color = (percent: number) =>
  percent >= 90 ? 'error' : percent >= 70 ? 'warning' : 'success'

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    const result = await next(e)
    const now = snapshot(await $.session.usage())
    await update($, usage, () => now)
    return result
  })

  on('session.measure', async ($, e, next) => {
    await update($, usage, () => snapshot(e))
    return next(e)
  })

  on('ui.render', { component: 'StatusLine' }, async ($, e, next) => {
    const now = await read($, usage)
    if (now === null) return next(e)

    const gauges = now.limits.map(l => ({
      label: LABELS[l.kind] ?? l.kind,
      percent: l.percentUsed,
      reset: resetText(l.kind, l.resetsAt),
    }))
    if (now.contextPercent !== null) {
      gauges.push({ label: '컨텍스트', percent: now.contextPercent, reset: '' })
    }
    // Without plan limits (API billing) the estimated cost is the useful figure.
    const hasCost = now.limits.length === 0 && now.usd > 0
    if (gauges.length === 0 && !hasCost) return next(e)

    const { Box, Text } = $.ui.resolve(e)
    const isWide = e.props.columns >= WIDE
    const own = (
      <Box flexDirection="row" gap={2}>
        {gauges.map(g => {
          const filled = Math.min(BAR_CELLS, Math.round((g.percent / 100) * BAR_CELLS))
          return (
            <Text>
              <Text dimColor>{g.label} </Text>
              {isWide && <Text color={color(g.percent)}>{'█'.repeat(filled)}</Text>}
              {isWide && <Text dimColor>{'░'.repeat(BAR_CELLS - filled)} </Text>}
              <Text color={color(g.percent)}>{Math.round(g.percent)}%</Text>
              {isWide && <Text dimColor>{g.reset}</Text>}
            </Text>
          )
        })}
        {hasCost && <Text dimColor>비용(추정) ${now.usd.toFixed(2)}</Text>}
      </Box>
    )
    // Keep what the statusLine command and other mods draw here.
    return (
      <Box flexDirection="column">
        {await next(e)}
        {own}
      </Box>
    )
  })
}
