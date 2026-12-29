#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
R="$(git -C "$DIR" rev-parse --show-toplevel)"

for f in "$DIR"/*.typ; do
  [ -e "$f" ] || continue
  base="${f%.typ}"
  typst compile --root "$R" --font-path "$R/.fonts" "$f" "${base}.svg"
done
