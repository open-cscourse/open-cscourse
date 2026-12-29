#!/usr/bin/env bash
# 由 .typ 源文件编译本目录的全部 SVG 原理图。
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
for f in diff_methods forward_jvp reverse_vjp matmul_bcast_vjp softmax_lse tape_topo checkpoint; do
  typst compile --root "$R" --font-path "$R/.fonts" "$f.typ" "$f.svg"
done
