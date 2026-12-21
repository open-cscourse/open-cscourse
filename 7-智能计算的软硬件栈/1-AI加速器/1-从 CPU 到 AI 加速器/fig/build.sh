#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
rm -f cpu_bottleneck.typ cpu_bottleneck.svg
for f in gemm_workload energy cpu_cycles vec_vs_mat dataflow_tile four_axes roofline; do
  $T "$f.typ" "$f.svg"
done
