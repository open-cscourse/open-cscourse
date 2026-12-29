// 9.2.1 跨层协同设计抽象层次栈与多保真度模拟器速度-精度谱系对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽度 14.10 cm，左半区 0..6.55，右半区 7.00..14.10
  content((3.27, 6.72), anchor: "center", small(text(fill: accent)[*（a）计算抽象层次栈与跨层协同增益*]))
  content((10.55, 6.72), anchor: "center", small(text(fill: purple)[*（b）体系结构探索工具的速度与保真度谱系*]))

  let layers = (
    (5.55, 6.32, [问题表述与应用需求\ （如全基因组读段映射）], grey.lighten(25%), ink),
    (4.68, 5.45, [算法与廉价过滤器\ （鸽巢原理筛除无效候选）], accent.lighten(88%), accent),
    (3.81, 4.58, [程序、数据布局与编译器\ （缓存分块对齐与向量化）], grey.lighten(25%), ink),
    (2.94, 3.71, [运行时与操作系统\ （页调度绑核与近存储卸载）], accent.lighten(88%), accent),
    (2.07, 2.84, [指令集与处理器微结构\ （乱序流水线与脉动阵列）], accent.lighten(88%), accent),
    (1.20, 1.97, [数字电路与物理器件\ （CMOS 晶体管或超导量子态）], purple.lighten(90%), purple),
  )

  for (y0, y1, label, bg_c, st_c) in layers {
    unit(draw, (0.0, y0), (4.35, y1), tiny(label), bg: bg_c, c: st_c, w: 0.8pt)
  }

  unit(draw, (4.60, 3.85), (6.55, 6.32),
    tiny[*跨层协同*\ 算法预过滤\ 配合近存储\ 与专用流水\ 省数据搬运\ 获百倍加速],
    bg: safe.lighten(91%), c: safe, w: 0.8pt)
  line((4.35, 5.06), (4.60, 5.06), stroke: 0.8pt + safe, mark: arrow(safe))
  line((4.35, 3.32), (4.60, 4.55), stroke: 0.8pt + safe, mark: arrow(safe))
  line((4.35, 2.45), (4.60, 4.20), stroke: 0.8pt + safe, mark: arrow(safe))

  unit(draw, (4.60, 1.20), (6.55, 3.65),
    tiny[*单层盲区*\ 非瓶颈层做\ 局部极值化\ 受阿姆达尔\ 定律严封顶\ 难抵搬运耗],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  unit(draw, (0.0, 0.08), (6.55, 0.96),
    tiny[多维代价闭合核算\ 性能外须核定硅片面积、热功耗、尾延迟与跨代移植成本],
    bg: gold.lighten(90%), c: gold, w: 0.75pt)

  let sims = (
    (5.38, 6.32, [*功能模拟器（如 QEMU）* \ 每秒 $10^8$ 至 $10^9$ 条指令，验证语义，无微结构时序], grey.lighten(25%), ink),
    (4.34, 5.28, [*指令踪迹驱动模拟器* \ 每秒 $10^6$ 至 $10^7$ 条指令，缺误推测与锁争用反馈], gold.lighten(91%), gold),
    (3.30, 4.24, [*周期级执行驱动模拟器（如 gem5）* \ 每秒 $10^4$ 至 $3 times 10^5$ 条指令，慢四五数量级，时序精确], warn.lighten(92%), warn),
    (2.26, 3.20, [*SimPoint 相位聚类采样模拟* \ 仅详测数千万代表性指令，百倍提速，误差常低于 $1%$], accent.lighten(88%), accent),
    (1.20, 2.16, [*FPGA 硬件原型与 RTL 物理综合* \ 每秒 $10^7$ 至 $10^8$ 周期，闭合核定面积、关键路径与功耗], safe.lighten(91%), safe),
  )

  for (y0, y1, desc, bg_c, st_c) in sims {
    unit(draw, (7.00, y0), (14.10, y1), tiny(desc), bg: bg_c, c: st_c, w: 0.8pt)
  }

  unit(draw, (7.00, 0.08), (14.10, 0.96),
    tiny[体系结构探索黄金组合\ 功能与采样周期模拟先收敛参数，再由 RTL 综合核定面积功耗],
    bg: purple.lighten(92%), c: purple, w: 0.75pt)
})
