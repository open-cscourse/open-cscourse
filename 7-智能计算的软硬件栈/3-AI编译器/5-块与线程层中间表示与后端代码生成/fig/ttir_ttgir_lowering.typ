// 7.3.5 从块级方言 TTIR 到线程布局方言 TTGIR 与目标指令的四级下降
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左列：四层 IR 下降
  card(draw, (0.0, 5.25), (7.6, 6.7),
    [块级方言 TTIR\ #small[`tensor<128x64xf16>` 单赋值流]],
    tone: "blue")
  line((3.8, 5.25), (3.8, 4.75), stroke: 0.85pt + c_blue, mark: arrow(c_blue))

  card(draw, (0.0, 3.3), (7.6, 4.75),
    [线程布局方言 TTGIR\ #small[类型挂载线程束分布式布局]],
    tone: "blue")
  line((3.8, 3.3), (3.8, 2.8), stroke: 0.85pt + c_blue, mark: arrow(c_blue))

  card(draw, (0.0, 1.35), (7.6, 2.8),
    [底层表示 LLVM IR\ #small[`addrspace` 指针与短向量]],
    tone: "grey")
  line((3.8, 1.35), (3.8, 0.85), stroke: 0.85pt + c_grey, mark: arrow(c_grey))

  card(draw, (0.0, -0.6), (7.6, 0.85),
    [目标指令 PTX / AMDGCN\ #small[矩阵原语、洗牌与物理寄存器]],
    tone: "green")

  // 右列：三项核心后端变换遍
  card(draw, (8.8, 4.35), (17.2, 6.2),
    [布局传播与共享内存异或混洗\ #small[消去冗余转换与 32 路存储体冲突]],
    tone: "blue")

  card(draw, (8.8, 2.15), (17.2, 4.0),
    [整除与连续性静态格推导\ #small[16 字节对齐合并为 `ld.global.v4.b32`]],
    tone: "green")

  card(draw, (8.8, -0.05), (17.2, 1.8),
    [指令重调度与物理寄存器分配\ #small[收缩存活区间并由 `ptxas` 产出机器码]],
    tone: "orange")

  line((8.8, 5.27), (7.6, 4.25), stroke: (paint: c_blue, thickness: 0.85pt, dash: "dashed"), mark: arrow(c_blue))
  line((8.8, 3.07), (7.6, 3.8), stroke: (paint: c_green, thickness: 0.85pt, dash: "dashed"), mark: arrow(c_green))
  line((8.8, 0.87), (7.6, 0.35), stroke: (paint: c_orange, thickness: 0.85pt, dash: "dashed"), mark: arrow(c_orange))
})
