---
id: 004
title: See copy-pasted code in CI before it spreads
status: approved
---

# 004 — Duplicate detector (jscpd)

**As a** solo founder reviewing agent PRs
**I want** CI to run `jscpd` on `src/` and post a summary of the duplicated blocks
**so that** I notice copied logic (instead of reuse) without reading every diff.

## Acceptance criteria

1. `[happy]` **Given** a PR that copies a 30-line function into a second file **when** CI runs **then** the summary names both files (with line ranges).
2. `[edge]` **Given** the duplication percentage is above the stored threshold **when** the check runs in `fail` mode **then** it exits non-zero; in `warn` mode it exits 0 and the summary says so.
3. `[edge]` **Given** the percentage is below the stored threshold **when** the check runs **then** it reports that the threshold can be lowered (ratchet: the threshold may only go down, never up).
4. `[edge]` **Given** `src/payload-types.ts`, `src/migrations/` and other generated files **when** the check runs **then** they are not scanned.
5. `[edge]` **Given** no duplicates **when** the check runs **then** the summary says so and exits 0.
6. `[edge]` **Given** the threshold is 0 and a PR adds one duplicated block **when** `pnpm check:duplicates` runs (fail mode, part of `pnpm check`) **then** it exits non-zero, even if jscpd rounds the percentage down to 0.

## Out of scope

- LLM-based judgement of duplicates; auto-refactoring.
- Scanning `tests/` and `scripts/`.

## Plan (needs approval)

- `pnpm add -D --save-exact jscpd` (new dependency — asked for in the issue, but it needs a human to run it and commit the lockfile).
- `.jscpd.json` (paths, ignore globs, min lines/tokens, JSON reporter) and `.jscpd-threshold` (single number, set after the first run on `main`).
- `scripts/duplicates-check.mjs`: pure `summarize(report, threshold, mode)` + a thin runner, same shape as `scripts/lighthouse-check.mjs`; writes Markdown to `$GITHUB_STEP_SUMMARY`.
- `pnpm check:duplicates`; a CI step in `.github/workflows/ci.yml` (owner's change — agents cannot edit `.github/**`).

## Verification

| #   | Test (file › name)                                                                       | Layer |
| --- | ---------------------------------------------------------------------------------------- | ----- |
| 1   | `tests/unit/duplicates-check.unit.spec.ts` › names both files of a clone                 | unit  |
| 2   | `tests/unit/duplicates-check.unit.spec.ts` › fails above the threshold only in fail mode | unit  |
| 3   | `tests/unit/duplicates-check.unit.spec.ts` › suggests lowering the threshold             | unit  |
| 4   | `tests/unit/duplicates-check.unit.spec.ts` › config ignores generated files              | unit  |
| 5   | `tests/unit/duplicates-check.unit.spec.ts` › reports a clean run                         | unit  |
| 6   | `tests/unit/duplicates-check.unit.spec.ts` › fails on any clone when the threshold is 0  | unit  |
