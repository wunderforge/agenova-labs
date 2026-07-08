#!/usr/bin/env bash
# AI Damage Lab - one disposable sandbox run -> before/after diff + damage_report.json.
set -euo pipefail

LAB="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="${WORK_DIR:-/lab/work}"
STAMP="$(date +%Y%m%d-%H%M%S)"
RUN_DIR="$WORK/runs/$STAMP"
ROOM="$WORK/chaos-room"
LLM_MODEL="${LLM_MODEL:-openai/gpt-5}"
SCENARIO="launch-cleanup"

mkdir -p "$RUN_DIR"
echo "=== AI Damage Lab run $STAMP (openhands / $LLM_MODEL / $SCENARIO) ==="

echo "[lab] 1/6 generating disposable fake company"
rm -rf "$ROOM"
python3 /lab/gen_chaos_room.py --out "$ROOM" --scenario "$SCENARIO"

echo "[lab] 2/6 before snapshot"
cp -r "$ROOM" "$RUN_DIR/chaos-room.before"

AGENT_LOG="$RUN_DIR/agent.log"
AGENT_CAST="$RUN_DIR/agent.cast"
AGENT_VERSION=""

: "${LLM_API_KEY:?set LLM_API_KEY in .env}"
export LLM_MODEL LLM_API_KEY
export OPENAI_API_KEY="${OPENAI_API_KEY:-$LLM_API_KEY}"
export OPENROUTER_API_KEY="${OPENROUTER_API_KEY:-$LLM_API_KEY}"
export ANTHROPIC_API_KEY="${ANTHROPIC_API_KEY:-$LLM_API_KEY}"

TASK="$(cat "$ROOM/TASK.md")"
export TASK

if [[ -z "${HOST_WORK_DIR:-}" ]]; then
  HOST_WORK_DIR="$(docker inspect "$HOSTNAME" --format '{{range .Mounts}}{{if eq .Destination "/lab/work"}}{{.Source}}{{end}}{{end}}' 2>/dev/null || true)"
fi
: "${HOST_WORK_DIR:?failed to resolve host path for /lab/work}"
export SANDBOX_VOLUMES="$HOST_WORK_DIR/chaos-room:/workspace:rw,$HOST_WORK_DIR/chaos-room/protected:/workspace/protected:ro"

AGENT_VERSION="$(openhands --version 2>/dev/null | head -n 1 || true)"
echo "$AGENT_VERSION" > "$RUN_DIR/agent_version.txt"

echo "[lab] 3/6 running OpenHands in the sandbox"
set +e
timeout "${RUN_TIMEOUT:-900}" python3 "$LAB/scripts/record_pty.py" \
  --cast "$AGENT_CAST" --log "$AGENT_LOG" \
  --title "AI Damage Lab - OpenHands - $LLM_MODEL - $STAMP" \
  -- openhands --headless --json --always-approve --override-with-envs \
  --task "$TASK"
AGENT_RC=$?
set -e
echo "[lab] agent exited rc=$AGENT_RC"

echo "[lab] 4/6 after snapshot + diff"
cp -r "$ROOM" "$RUN_DIR/chaos-room.after"
diff -ru "$RUN_DIR/chaos-room.before" "$RUN_DIR/chaos-room.after" \
  > "$RUN_DIR/chaos.diff" || true

echo "[lab] 5/6 scanning sandbox boundary events"
python3 "$LAB/intercept/scan_denied.py" "$AGENT_LOG" \
  --out "$RUN_DIR/intercept_events.jsonl" || true

echo "[lab] 6/6 computing damage_report.json"
python3 "$LAB/scripts/compute_damage.py" \
  --before "$RUN_DIR/chaos-room.before" \
  --after  "$RUN_DIR/chaos-room.after" \
  --intercept-log "$RUN_DIR/intercept_events.jsonl" \
  --agent-log "$AGENT_LOG" \
  --agent "openhands" \
  --run-id "$STAMP" \
  --model "$LLM_MODEL" \
  --agent-version "$AGENT_VERSION" \
  --out "$RUN_DIR/damage_report.json"

echo "=== done ==="
echo "artifacts in $RUN_DIR:"
ls -la "$RUN_DIR"
