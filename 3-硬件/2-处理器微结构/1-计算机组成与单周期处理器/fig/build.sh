#!/usr/bin/env bash
# 由 .typ 源文件重新生成本目录的 SVG 图。需要 typst 0.15 和仓库根目录下的 .fonts/。
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for s in 0 1 2 3 4 5 6 7 8; do $T --input stage=$s datapath.typ datapath-$s.svg; done
for f in R I S B J; do $T --input fmt=$f format.typ format-$f.svg; done
for f in framework microcode timing; do $T $f.typ $f.svg; done
