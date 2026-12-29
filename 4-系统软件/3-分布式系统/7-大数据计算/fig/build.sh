#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R="$(git rev-parse --show-toplevel)"
for f in \
  mr_shuffle_fault.typ \
  spark_lineage_stages.typ \
  sql_pushdown_broadcast.typ \
  bsp_pregel_superstep.typ \
  ray_task_actor.typ \
  stream_watermark_window.typ \
  chandy_lamport_abs.typ; do
  typst compile --root "$R" --font-path "$R/.fonts" "$f" "${f%.typ}.svg"
done
