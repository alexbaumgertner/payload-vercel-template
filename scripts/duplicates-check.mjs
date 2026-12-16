#!/usr/bin/env node
// Duplicate-code report for CI (jscpd). Runs jscpd with `.jscpd.json`, then summarises the JSON report.
//
//   node scripts/duplicates-check.mjs [warn|fail]      (default: warn; `pnpm check:duplicates` uses fail)
//
// The threshold lives in `.jscpd-threshold` (a single number, percent of duplicated lines). Ratchet: it may only
// go down. In `warn` mode the exit code is always 0; in `fail` mode it is 1 above the threshold
// (with threshold 0: on any duplicated block).
// The Markdown summary goes to $GITHUB_STEP_SUMMARY when set, otherwise to stdout.

import { spawnSync } from 'node:child_process'
import { appendFileSync, existsSync, readFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const REPORT = '.jscpd-report/jscpd-report.json'
const THRESHOLD_FILE = '.jscpd-threshold'

/** Strip the `src/` prefix noise: jscpd reports paths relative to the cwd already. */
function range(file) {
  return `\`${file.name}\` ${file.startLoc?.line ?? file.start}–${file.endLoc?.line ?? file.end}`
}

/**
 * Pure: report (jscpd JSON) + threshold (percent) + mode → { exitCode, markdown }.
 * `fail` exits 1 only when the percentage is above the threshold (threshold 0: any clone fails).
 */
export function summarize(report, threshold, mode = 'warn') {
  const clones = report.duplicates ?? []
  const percentage = Number(report.statistics?.total?.percentage ?? 0)
  const lines = ['### Duplicate code (jscpd)', '']

  if (clones.length === 0) {
    lines.push('No duplicated blocks found.')
    return { exitCode: 0, markdown: lines.join('\n') + '\n' }
  }

  // With a zero threshold any clone counts: jscpd can round a tiny clone down to 0%.
  const above = percentage > threshold || (threshold === 0 && clones.length > 0)
  lines.push(
    `${clones.length} duplicated block(s), ${percentage}% of lines (threshold ${threshold}%, mode \`${mode}\`).`,
    '',
  )
  for (const clone of clones) {
    lines.push(`- ${range(clone.firstFile)} ↔ ${range(clone.secondFile)} (${clone.lines} lines)`)
  }
  lines.push('')
  if (above) {
    lines.push(
      mode === 'fail'
        ? `**Above the threshold — failing.**`
        : `Above the threshold, but mode is \`warn\`: not failing.`,
    )
  } else if (percentage < threshold) {
    lines.push(
      `Below the threshold: lower \`${THRESHOLD_FILE}\` to ${percentage} (it may only go down).`,
    )
  }
  return { exitCode: above && mode === 'fail' ? 1 : 0, markdown: lines.join('\n') + '\n' }
}

if (process.argv[1] && fileURLToPath(import.meta.url) === process.argv[1]) {
  const mode = process.argv[2] === 'fail' ? 'fail' : 'warn'
  const run = spawnSync('pnpm', ['exec', 'jscpd'], { stdio: 'inherit' })
  if (run.status !== 0 || !existsSync(REPORT)) {
    console.error('jscpd did not produce a report')
    process.exit(2)
  }
  const threshold = existsSync(THRESHOLD_FILE)
    ? Number(readFileSync(THRESHOLD_FILE, 'utf8').trim())
    : 0
  if (!Number.isFinite(threshold)) {
    console.error(`${THRESHOLD_FILE} must hold a single number`)
    process.exit(2)
  }
  const { exitCode, markdown } = summarize(
    JSON.parse(readFileSync(REPORT, 'utf8')),
    threshold,
    mode,
  )
  console.log(markdown)
  if (process.env.GITHUB_STEP_SUMMARY) appendFileSync(process.env.GITHUB_STEP_SUMMARY, markdown)
  process.exit(exitCode)
}
