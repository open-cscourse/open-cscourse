#!/usr/bin/env bash
# 由 .typ 源文件重新生成本目录全部 SVG 矢量图。
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
for f in ir_funnel tac_cfg ssa_dom_phi llvm_hierarchy mem2reg_lift ssa_const_dce pass_manager; do
  typst compile --root "$R" --font-path "$R/.fonts" "$f.typ" "$f.svg"
done
