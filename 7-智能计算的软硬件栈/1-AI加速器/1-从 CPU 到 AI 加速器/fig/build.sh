#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for f in roofline energy cpu_bottleneck four_axes dataflow_tile; do
  $T "$f.typ" "$f.svg"
done
