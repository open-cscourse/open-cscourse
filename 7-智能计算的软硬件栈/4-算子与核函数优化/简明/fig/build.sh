#!/usr/bin/env bash
# 由 .typ 源文件重新生成本目录的 SVG 矢量图。依赖 typst 与仓库根目录 .fonts/。
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for s in 0 1; do $T --input stage=$s roof.typ roof-$s.svg; done
for s in 0 1 2; do $T --input stage=$s core.typ core-$s.svg; done
for s in 0 1; do $T --input stage=$s shape.typ shape-$s.svg; done
for s in 0 1; do $T --input stage=$s stack.typ stack-$s.svg; done
