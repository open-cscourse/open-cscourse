#!/usr/bin/env bash
# 由 .typ 源文件重新生成本目录的 SVG 图。需要 typst 0.15 和仓库根目录下的 .fonts/。
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for f in idle fine; do $T --input fig=$f timeline.typ timeline-$f.svg; done
for f in compare fine coarse; do $T --input fig=$f lanes.typ lanes-$f.svg; done
for s in 0 1 2; do $T --input stage=$s arch.typ arch-$s.svg; done
for f in shared race amo cache hetero amdahl; do $T --input fig=$f multicore.typ multicore-$f.svg; done
$T smt.typ smt.svg
