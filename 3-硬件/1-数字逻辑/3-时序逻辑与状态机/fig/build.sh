#!/usr/bin/env bash
# 由 .typ 源文件重新生成本目录的 SVG 图。需要 typst 0.15 和仓库根目录下的 .fonts/。
# wave.json 由 ../code/wave.py 生成：python3 ../code/wave.py wave.json
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for v in ms wave; do $T --input v=$v dff.typ dff-$v.svg; done
for v in cell array; do $T --input v=$v sram.typ sram-$v.svg; done
for v in diagram hw; do $T --input v=$v fsm.typ fsm-$v.svg; done
for f in loop srlatch dlatch register counter regfile setup sta sync; do $T $f.typ $f.svg; done
