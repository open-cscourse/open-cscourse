// 3.6.2 可综合同步 RTL 铁律、复位同步器与格雷码跨时钟域异步 FIFO 架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 同步 RTL 编码铁律与异步复位同步释放 (0 .. 6.70)
  rect((0, 0.10), (6.70, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.35, 6.22), anchor: "center", [*可综合同步编码铁律与异步复位同步释放*])

  unit(draw, (0.22, 4.42), (3.24, 5.88),
    [*组合逻辑块*\ #tiny[`always_comb` 用 `=`\ 首行赋全分支默认值\ 根除意外锁存器]],
    new: true)
  unit(draw, (3.46, 4.42), (6.48, 5.88),
    [*时序寄存器块*\ #tiny[`always_ff` 用 `<=`\ 仅在时钟上升沿采样\ 根除仿真读写竞态]],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (0.22, 3.24), (6.48, 4.24),
    [*三段式有限状态机职责解耦*\ #tiny[现态寄存、次态组合译码与打拍输出三级解耦消毛刺]],
    bg: white, c: accent)

  // 下框 异步复位同步释放器 (0.26 .. 3.06)
  rect((0.22, 0.26), (6.48, 3.06), radius: 0.10, fill: white, stroke: 0.85pt + warn)
  content((3.35, 2.80), anchor: "center", small(text(fill: warn)[*异步复位同步释放器（Reset Synchronizer）*]))

  unit(draw, (0.38, 1.46), (1.76, 2.52),
    [*恒高源*\ #tiny[`1'b1`\ 数据端]], bg: grey.lighten(35%), c: ink)
  unit(draw, (2.18, 1.46), (3.92, 2.52),
    [*首级触发器*\ #tiny[`rst_meta`\ 异步清零]], bg: warn.lighten(92%), c: warn)
  unit(draw, (4.34, 1.46), (6.32, 2.52),
    [*次级触发器*\ #tiny[`sync_rst_n`\ 对齐时钟释放]], bg: okcol.lighten(90%), c: okcol)

  line((1.76, 1.99), (2.18, 1.99), stroke: 0.8pt + ink, mark: arrow(ink))
  line((3.92, 1.99), (4.34, 1.99), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (0.38, 0.40), (6.32, 1.30),
    tiny[异步拉低 `arst_n` 无时钟亦立即清零全部寄存器\ 释放时经两级触发器对齐上升沿，消除恢复亚稳态],
    bg: grey.lighten(40%), c: ink.lighten(30%))

  // 右栏 跨时钟域（CDC）格雷码异步 FIFO (6.96 .. 14.20)
  rect((6.96, 0.10), (W, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.58, 6.22), anchor: "center", [*跨异步时钟域双触发器与格雷码异步 FIFO*])

  // 写时钟域与读时钟域框
  unit(draw, (7.18, 4.52), (9.32, 5.88),
    [*写域 `clk_w`*\ #tiny[`wbin` 转格雷码\ `b ^ (b >> 1)`]], new: true)
  unit(draw, (9.66, 4.52), (11.50, 5.88),
    [*双触发器组*\ #tiny[读时钟两级采样\ 滤除亚稳态震荡]], bg: warn.lighten(92%), c: warn)
  unit(draw, (11.84, 4.52), (13.98, 5.88),
    [*读域 `clk_r`*\ #tiny[比对同步写指针\ 判定非空可弹出]], bg: okcol.lighten(90%), c: okcol)

  line((9.32, 5.20), (9.66, 5.20), stroke: 0.8pt + accent, mark: arrow(accent))
  line((11.50, 5.20), (11.84, 5.20), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (7.18, 3.12), (10.42, 4.30),
    [*双口数据存储阵列*\ #tiny[`clk_w` 按低位写数据\ `clk_r` 按低位读数据]], bg: white, c: ink)
  unit(draw, (10.74, 3.12), (13.98, 4.30),
    [*反向读指针同步链*\ #tiny[`rgray` 经两级 `clk_w`\ 触发器回传判队列满]], bg: white, c: accent)

  // 下部 二进制多比特翻转撕裂对比格雷码单比特跳变
  unit(draw, (7.18, 1.70), (13.98, 2.90),
    [*禁止多比特二进制指针直接跨时钟域*\ #tiny[如 `0111` 跳变至 `1000` 四位同翻，偏斜与亚稳态\ 会令接收端采出 `14` 种撕裂伪值，诱发假空假满错乱]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (7.18, 0.28), (13.98, 1.50),
    [*格雷码相邻跳变仅单比特翻转的安全机理*\ #tiny[每次递增至多 `1` 位变化，接收端即便撞上亚稳态窗口\ 仅会采到跳变前旧值或跳变后新值，消除撕裂伪值]],
    bg: okcol.lighten(90%), c: okcol)
})
