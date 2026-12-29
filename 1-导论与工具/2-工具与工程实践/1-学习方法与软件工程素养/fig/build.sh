#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R="$(git rev-parse --show-toplevel)"
for f in authority_loop.typ scientific_debug.typ ai_collaboration.typ abstraction_contract.typ incremental_dev.typ defensive_hygiene.typ code_reading.typ; do
  typst compile --root "$R" --font-path "$R/.fonts" "$f" "${f%.typ}.svg"
done
