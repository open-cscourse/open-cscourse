#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
R="$(git rev-parse --show-toplevel)"
for f in \
  parallel_skew_serdes.typ \
  axi_channels_ooo.typ \
  pcie_tree_stack.typ \
  pcie_split_credit.typ \
  pcie_mps_efficiency.typ \
  cxl_three_protocols.typ \
  nvlink_nvswitch_fabric.typ; do
  typst compile --root "$R" --font-path "$R/.fonts" "$f" "${f%.typ}.svg"
done
