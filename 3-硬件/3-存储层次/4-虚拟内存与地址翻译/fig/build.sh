#!/usr/bin/env bash
# 由 .typ 源文件重新生成本目录的 SVG 图。需要 typst 0.15 和仓库根目录下的 .fonts/。
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for v in va pte3 pte4 satp; do $T --input view=$v sv32.typ sv32-$v.svg; done
for p in hit miss; do $T --input path=$p tlb.typ tlb-$p.svg; done
for f in conflict bound paging walk superpage vipt cost; do $T $f.typ $f.svg; done
