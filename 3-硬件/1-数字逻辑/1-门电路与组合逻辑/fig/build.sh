#!/usr/bin/env bash
# 由 .typ 源文件重新生成本目录的 SVG 图。需要 typst 0.15 和仓库根目录下的 .fonts/。
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for g in inv nand nor; do $T --input g=$g cmos.typ cmos-$g.svg; done
for v in raw min; do $T --input v=$v sop.typ sop-$v.svg; done
for v in maj four; do $T --input v=$v kmap.typ kmap-$v.svg; done
for v in mux delay; do $T --input v=$v mux.typ mux-$v.svg; done
for v in net table; do $T --input v=$v netlist.typ netlist-$v.svg; done
for f in switch nandgates decoder equal glitch; do $T $f.typ $f.svg; done
