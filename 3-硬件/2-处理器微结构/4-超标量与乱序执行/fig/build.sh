#!/usr/bin/env bash
# 由 .typ 源文件重新生成本目录的 SVG 图。需要 typst 0.15、仓库根目录下的 .fonts/ 和一个 C 编译器。
# 流水线视图（trace-*.svg）的数据来自模拟器的实际输出：先编译 code/ 下的各阶段，再由 gen_trace.py 转成 JSON。
set -euo pipefail
cd "$(dirname "$0")"
R=$(git rev-parse --show-toplevel)
T="typst compile --root $R --font-path $R/.fonts"
for s in dual score rename rob ckpt exc lsq; do
  cc -std=c11 -O1 -o ../code/$s ../code/$s.c ../code/main.c
done
python3 gen_trace.py > /dev/null
for n in dual score rename forward-rob forward-lsq branchy-rob branchy-ckpt; do
  $T --input name=$n trace.typ trace-$n.svg
done
$T --input name=rob --input hl=C trace.typ trace-rob.svg
$T --input name=exc --input hl=E trace.typ trace-exc.svg
for f in ilp dual score false rename iq rob ckpt exc lsq mdp core vliw cmp; do $T $f.typ $f.svg; done
