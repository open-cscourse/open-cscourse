#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
ROOT="$(git rev-parse --show-toplevel)"
for f in *.typ; do
  [ "$f" = "common.typ" ] && continue
  typst compile --root "$ROOT" --font-path "$ROOT/.fonts" "$f" "${f%.typ}.svg"
done
