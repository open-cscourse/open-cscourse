#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R="$(git rev-parse --show-toplevel)"
for f in *.typ; do
  [ "$f" = "common.typ" ] && continue
  typst compile --root "$R" --font-path "$R/.fonts" "$f" "${f%.typ}.svg"
done
