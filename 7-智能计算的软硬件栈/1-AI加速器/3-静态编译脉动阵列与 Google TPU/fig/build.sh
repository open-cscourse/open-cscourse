#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for f in systolic size_scaling tpu_arch torus_ocs; do
  $T "$f.typ" "$f.svg"
done
