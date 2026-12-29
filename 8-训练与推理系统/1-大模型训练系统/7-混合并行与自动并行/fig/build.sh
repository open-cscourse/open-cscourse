#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DIR"
R="$(git rev-parse --show-toplevel)"

for typ in "$DIR"/*.typ; do
  svg="${typ%.typ}.svg"
  typst compile --root "$R" --font-path "$R/.fonts" "$typ" "$svg"
done
