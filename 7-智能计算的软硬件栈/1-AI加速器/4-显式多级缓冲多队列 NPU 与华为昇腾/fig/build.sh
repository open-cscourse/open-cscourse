#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for f in davinci_core cube_vs_2d mem_4level queues_supernode; do
  $T "$f.typ" "$f.svg"
done
