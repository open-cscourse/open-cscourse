#!/usr/bin/env bash
# One 节 -> one pptx. Usage: build_slides.sh <章号>.<节号>
set -euo pipefail
cd "$(dirname "$0")/.."
python3 scripts/assemble_slides.py "$1"
src=$(ls build/slides/"$1"-*.md)
out="${src%.md}.pptx"
pandoc "$src" -t pptx --slide-level=2 -o "$out"
echo "$out: $(du -h "$out" | cut -f1)"
