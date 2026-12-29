#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
R="$(git -C "$DIR" rev-parse --show-toplevel)"

for typ_file in "$DIR"/*.typ; do
  svg_file="${typ_file%.typ}.svg"
  typst compile --root "$R" --font-path "$R/.fonts" "$typ_file" "$svg_file"
done
