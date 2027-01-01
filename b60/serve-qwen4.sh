#!/bin/bash
# llama-swap "cmd" for Qwen4 on the user's Strata fork (branch b60, 2026-12-25).
# Fork Terminal (.venv) + fork q4_lite SYCL engine built for bmg-g21 (B60), 256K, MTP via
# STRATA_B60_MTP=1 (fork patch in terminal/strata_control/qwen4_fit.py), prefill 16384,
# int8 KV, CPU picture reader. Replaces the release wrapper's serve_mtp.py monkeypatch.
# Usage: serve-qwen4.sh <port>
PORT=${1:?port}
F=/home/tperri/ai/strata-fork
cd "$F/terminal" || exit 1
# the engine must never start next to llama.cpp's qwen4 on the router
curl -s -m 5 -o /dev/null -X POST -H 'Content-Type: application/json' -d '{"model":"qwen4-35b-a3b-q4"}' http://127.0.0.1:8082/models/unload
export STRATA_B60_MTP=1 ZES_ENABLE_SYSMAN=1 SYCL_CACHE_PERSISTENT=0
setsid "$F/terminal/.venv/bin/python" -m serve.server --engine strata --config "$F/b60/qwen4.json" \
  --host 127.0.0.1 --port "$PORT" --no-api-key &
PID=$!
stop() {
  kill -TERM -- "-$PID" 2>/dev/null
  for _ in $(seq 60); do
    pgrep -s "$PID" >/dev/null || break
    sleep 0.5
  done
  kill -KILL -- "-$PID" 2>/dev/null
  pkill -KILL -f "$F/out-q4-lite-sycl/.*/strata" 2>/dev/null
  exit 0
}
trap stop TERM INT
wait "$PID"
