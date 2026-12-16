#!/usr/bin/env bash
# Usage of one Claude run: a Job summary row and agent-usage.json for the artifact.
# No LLM: only jq over claude-code-action's execution_file.
# Input (env): EXECUTION_FILE, KIND, NUMBER, ROUND, CONCLUSION.
# Accounting errors do not fail the run: the step uses continue-on-error.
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
  echo "### Agent usage"
  echo
  echo "| Issue/PR | Kind | Round | Model | Turns | Tokens in/out | Cache read/write | \$ (API equiv.) | Time, s |"
  echo "|---|---|---|---|---|---|---|---|---|"
  jq -r '"| #\(.number // "?") | \(.kind) | \(.round // 0) | \(.model // "?") | \(.turns // "?") | \(.input_tokens // "?")/\(.output_tokens // "?") | \(.cache_read // "?")/\(.cache_write // "?") | \(.cost_usd // "?") | \(.duration_s // "?") |"' "$out"
} >> "$GITHUB_STEP_SUMMARY"

cat "$out"
