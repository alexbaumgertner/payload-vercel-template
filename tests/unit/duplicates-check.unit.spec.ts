import { readFileSync } from 'node:fs'

import { describe, expect, test } from 'vitest'

import { summarize } from '../../scripts/duplicates-check.mjs'

const clone = {
  lines: 30,
  firstFile: { name: 'src/lib/a.ts', start: 10, end: 40 },
  secondFile: { name: 'src/lib/b.ts', start: 5, end: 35 },
}

function report(percentage: number, duplicates: unknown[] = [clone]) {
  return { statistics: { total: { percentage } }, duplicates }
}

describe('duplicates-check', () => {
  test('names both files of a clone', () => {
    const { markdown } = summarize(report(2), 5)
    expect(markdown).toContain('`src/lib/a.ts` 10–40')
    expect(markdown).toContain('`src/lib/b.ts` 5–35')
  })

  test('fails above the threshold only in fail mode', () => {
    expect(summarize(report(8), 5, 'fail').exitCode).toBe(1)
    const warn = summarize(report(8), 5, 'warn')
    expect(warn.exitCode).toBe(0)
    expect(warn.markdown).toContain('mode is `warn`')
  })

  test('fails on any clone when the threshold is 0', () => {
    expect(summarize(report(0.3), 0, 'fail').exitCode).toBe(1)
    // jscpd can round a tiny clone down to 0%: it still fails.
    const rounded = summarize(report(0), 0, 'fail')
    expect(rounded.exitCode).toBe(1)
    expect(rounded.markdown).toContain('failing')
  })

  test('suggests lowering the threshold', () => {
    const { exitCode, markdown } = summarize(report(2), 5, 'fail')
    expect(exitCode).toBe(0)
    expect(markdown).toContain('lower `.jscpd-threshold` to 2')
  })

  test('config ignores generated files', () => {
    const config = JSON.parse(readFileSync('.jscpd.json', 'utf8')) as { ignore: string[] }
    const ignored = config.ignore.join(' ')
    expect(ignored).toContain('payload-types.ts')
    expect(ignored).toContain('migrations')
    expect(ignored).toContain('(payload)')
  })

  test('reports a clean run', () => {
    const { exitCode, markdown } = summarize(report(0, []), 5, 'fail')
    expect(exitCode).toBe(0)
    expect(markdown).toContain('No duplicated blocks')
  })
})
