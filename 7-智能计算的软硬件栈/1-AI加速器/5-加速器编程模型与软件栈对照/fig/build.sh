#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for f in abstract_hw three_models sync_fusion sw_stack; do
  $T "$f.typ" "$f.svg"
done
