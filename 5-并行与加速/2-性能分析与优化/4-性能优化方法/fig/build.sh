#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R="$(git rev-parse --show-toplevel)"
for f in opt_cycle.typ opt_hierarchy.typ stop_boundary.typ work_and_fastpath.typ cache_and_batch.typ case_roofline_trajectory.typ case_waterfall.typ; do
  typst compile --root "$R" --font-path "$R/.fonts" "$f" "${f%.typ}.svg"
done
