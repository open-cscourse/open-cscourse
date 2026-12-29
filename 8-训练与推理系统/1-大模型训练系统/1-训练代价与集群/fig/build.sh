#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)

for src in *.typ; do
  out="${src%.typ}.svg"
  typst compile --root "$R" --font-path "$R/.fonts" "$src" "$out"
done
