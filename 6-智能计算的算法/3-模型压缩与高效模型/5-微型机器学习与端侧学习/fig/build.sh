#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R="$(git rev-parse --show-toplevel)"
for f in mcu_asymmetric_memory.typ mcunet_codesign.typ patch_inference.typ partial_update_comparison.typ input_channel_slicing.typ tte_compile_pipeline.typ continual_learning_routes.typ; do
  typst compile --root "$R" --font-path "$R/.fonts" "$f" "${f%.typ}.svg"
done
