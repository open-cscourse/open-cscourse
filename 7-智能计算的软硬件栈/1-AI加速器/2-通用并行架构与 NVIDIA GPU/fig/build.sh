#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for f in sm_arch warp_hide diverge mem_bank tc_pipe nvlink_scale; do
  $T "$f.typ" "$f.svg"
done
