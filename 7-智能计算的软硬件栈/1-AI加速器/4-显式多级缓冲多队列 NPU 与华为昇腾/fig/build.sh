#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
rm -f queues_supernode.typ queues_supernode.svg
for f in davinci_core cube_vs_2d mem_4level queue_wave mlu_supernode; do
  $T "$f.typ" "$f.svg"
done
