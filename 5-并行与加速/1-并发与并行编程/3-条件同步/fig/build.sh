#!/usr/bin/env bash
# 由 .typ 源文件重新生成本目录的 SVG 图。需要 typst 0.15 和仓库根目录下的 .fonts/。
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for f in queue wait cv lost whileif herd sem phil philfix rw barrier pool tree; do
  $T $f.typ $f.svg
done
