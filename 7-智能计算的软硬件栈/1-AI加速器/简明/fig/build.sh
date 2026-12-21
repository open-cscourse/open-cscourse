#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for f in roofline cpu_cycles vec_vs_mat four_axes dataflow_tile sm_arch systolic davinci_core three_models; do
  $T "$f.typ" "$f.svg"
done
