#!/usr/bin/env bash
# Учёт расхода одного запуска Claude: строка в Job summary и agent-usage.json для артефакта.
# Без LLM: только jq по execution_file из claude-code-action.
# Вход (env): EXECUTION_FILE, KIND, NUMBER, ROUND, CONCLUSION.
# Ошибки учёта не валят запуск: шаг вызывается с continue-on-error.
set -uo pipefail

out="agent-usage.json"
file="${EXECUTION_FILE:-}"

if [ -n "$file" ] && [ -f "$file" ]; then
  jq -c \
    --arg repo "$GITHUB_REPOSITORY" --arg kind "$KIND" --arg number "$NUMBER" \
    --arg round "${ROUND:-0}" --arg conclusion "${CONCLUSION:-unknown}" \
    --arg run_id "$GITHUB_RUN_ID" --arg attempt "$GITHUB_RUN_ATTEMPT" --arg job "$GITHUB_JOB" '
    (if type == "array" then . else [.] end) as $m
    | ($m | map(select(.type == "result")) | last) as $r
    | ($m | map(select(.type == "system" and .subtype == "init")) | first) as $i
    | {
        ts: (now | todate),
        repo: $repo, number: ($number | tonumber? // null), kind: $kind,
        round: ($round | tonumber? // 0), conclusion: $conclusion,
        model: ($i.model // null),
        turns: ($r.num_turns // null),
        duration_s: (if $r.duration_ms then ($r.duration_ms / 1000 | floor) else null end),
        input_tokens: ($r.usage.input_tokens // null),
        output_tokens: ($r.usage.output_tokens // null),
        cache_read: ($r.usage.cache_read_input_tokens // null),
        cache_write: ($r.usage.cache_creation_input_tokens // null),
        cost_usd: ($r.total_cost_usd // null),
        run_id: ($run_id | tonumber), attempt: ($attempt | tonumber), job: $job
      }' "$file" > "$out" || echo '{}' > "$out"
else
  jq -nc --arg repo "$GITHUB_REPOSITORY" --arg kind "$KIND" --arg number "$NUMBER" \
    --arg run_id "$GITHUB_RUN_ID" --arg job "$GITHUB_JOB" --arg conclusion "${CONCLUSION:-unknown}" \
    '{ts: (now | todate), repo: $repo, number: ($number | tonumber? // null), kind: $kind,
      conclusion: $conclusion, cost_usd: null, run_id: ($run_id | tonumber), job: $job}' > "$out"
fi

{
  echo "### Расход агента"
  echo
  echo "| Issue/PR | Тип | Круг | Модель | Ходы | Токены in/out | Cache read/write | \$ (API-экв.) | Время, с |"
  echo "|---|---|---|---|---|---|---|---|---|"
  jq -r '"| #\(.number // "?") | \(.kind) | \(.round // 0) | \(.model // "?") | \(.turns // "?") | \(.input_tokens // "?")/\(.output_tokens // "?") | \(.cache_read // "?")/\(.cache_write // "?") | \(.cost_usd // "?") | \(.duration_s // "?") |"' "$out"
} >> "$GITHUB_STEP_SUMMARY"

cat "$out"
