import { expect, test } from 'claude-code/testing'

const line = (columns: number) =>
  ({
    plugin: 'usage-line',
    component: 'StatusLine',
    surface: 'terminal',
    props: { text: null, isManaged: false, isWorking: false, maxRows: 5, columns },
  }) as const

const measure = {
  context: { window: 200000, tokens: 24000, percent: 12 },
  rateLimits: [
    { kind: 'five_hour', percentUsed: 23.5, resetsAt: '2026-12-22T06:00:00Z' },
    { kind: 'seven_day', percentUsed: 91, resetsAt: '2026-12-25T06:00:00Z' },
  ],
  cost: { usd: 1.234 },
}

test('limits and context are drawn after a measure', async ($, on) => {
  on('session.measure', (_, e) => ({ changed: e.changed }))
  await $.session.measure({ ...measure, changed: ['context', 'rateLimits'] })
  for (const columns of [140, 60]) {
    const ui = await $.ui.mount(line(columns))
    expect(await ui.find({ type: 'Text', text: /5시간.*24%/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /주간.*91%/ })).toBeDefined()
    expect(await ui.find({ type: 'Text', text: /컨텍스트.*12%/ })).toBeDefined()
    const reset = await ui.find({ type: 'Text', text: /초기화/ })
    expect(reset !== undefined).toBe(columns === 140)
    await ui.unmount()
  }
})

test('the estimated cost shows only without plan limits', async ($, on) => {
  on('session.measure', (_, e) => ({ changed: e.changed }))
  await $.session.measure({ ...measure, rateLimits: [], changed: ['cost'] })
  const ui = await $.ui.mount(line(140))
  expect(await ui.find({ type: 'Text', text: /\$1\.23/ })).toBeDefined()
  await ui.unmount()
})
