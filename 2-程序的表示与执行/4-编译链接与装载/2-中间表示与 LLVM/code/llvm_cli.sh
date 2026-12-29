#!/usr/bin/env bash
# Clang + LLVM 工具链分阶段拆解示例（需本机安装 clang/opt/llc）
clang -E -c sum_step.c -o sum_step.i
clang -O0 -Xclang -disable-O0-optnone -S -emit-llvm sum_step.c -o sum_step_mem.ll
opt -S -passes='mem2reg' sum_step_mem.ll -o sum_step_ssa.ll
opt -S -passes='sccp,dce' sum_step_ssa.ll -o sum_step_opt.ll
llc sum_step_opt.ll -o sum_step.s
clang -ccc-print-phases sum_step.c
