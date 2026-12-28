// 5.2.5 分支预测失败冲刷 vs 标量条件传送 cmov vs 八路 SIMD 掩码谓词化流水线对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.00

  // 泳道 1: 条件分支在随机数据下的冲刷惩罚
  rect((0, 4.62), (W, 6.52), radius: 0.10, fill: warn.lighten(94%), stroke: 0.85pt + warn)
  content((0.24, 6.22), anchor: "west", small(text(fill: warn)[*1. 数据相关条件分支（随机输入预测错误率约 50%，阻断自动向量化）*]))
  unit(draw, (0.24, 4.84), (2.46, 5.86), tiny[取指译码并投机\ 进入预测分支], bg: white, c: warn)
  unit(draw, (2.74, 4.84), (4.86, 5.86), tiny[执行级比较发现\ 方向预测错误], bg: warn.lighten(84%), c: warn)
  unit(draw, (5.14, 4.84), (9.58, 5.86), tiny[*流水线冲刷气泡（约 16 周期惩罚）*\ 清空重排序缓冲内的错误投机指令], bg: warn.lighten(76%), c: warn, w: 0.95pt)
  unit(draw, (9.86, 4.84), (13.76, 5.86), tiny[重取正确路径指令\ *期望 `CPE = 10.00`*], bg: white, c: warn)
  line((2.46, 5.35), (2.74, 5.35), stroke: 0.8pt + warn, mark: arrow(warn))
  line((4.86, 5.35), (5.14, 5.35), stroke: 0.8pt + warn, mark: arrow(warn))
  line((9.58, 5.35), (9.86, 5.35), stroke: 0.8pt + warn, mark: arrow(warn))

  // 泳道 2: 标量无分支条件传送 cmov
  rect((0, 2.38), (9.32, 4.36), radius: 0.10, fill: accent.lighten(93%), stroke: 0.85pt + accent)
  content((0.24, 4.06), anchor: "west", small(text(fill: accent)[*2. 标量无分支条件传送（控制依赖转化为纯数据依赖）*]))
  unit(draw, (0.22, 2.58), (2.96, 3.72), tiny[无条件同算两路值\ 快路 `1` 拍、慢路 `2` 拍], bg: white, c: accent)
  unit(draw, (3.24, 2.58), (6.08, 3.72), tiny[`cmp` 与 `cmovg` 指令\ 按标志位选值（`0.5` 拍）], bg: accent.lighten(82%), c: accent)
  unit(draw, (6.36, 2.58), (9.10, 3.72), tiny[指令流连续零冲刷\ *`CPE = 3.50`*（`2.86x`）], bg: white, c: accent)
  line((2.96, 3.15), (3.24, 3.15), stroke: 0.8pt + accent, mark: arrow(accent))
  line((6.08, 3.15), (6.36, 3.15), stroke: 0.8pt + accent, mark: arrow(accent))

  // 泳道 3: 8路 SIMD 掩码谓词化
  rect((0, 0.10), (9.32, 2.12), radius: 0.10, fill: okcol.lighten(93%), stroke: 0.85pt + okcol)
  content((0.24, 1.82), anchor: "west", small(text(fill: okcol)[*3. 八路 SIMD 掩码谓词化执行（向量比较掩码与混合归并）*]))
  unit(draw, (0.22, 0.30), (2.96, 1.46), tiny[`vcmpgtpd` 单条指令\ 生成 8 车道布尔掩码], bg: white, c: okcol)
  unit(draw, (3.24, 0.30), (6.08, 1.46), tiny[向量同算两路 8 元素\ `vblendvpd` 按掩码拼合], bg: okcol.lighten(82%), c: okcol)
  unit(draw, (6.36, 0.30), (9.10, 1.46), tiny[单步吞吐 8 个双精度\ *`0.4375` 拍*（`22.9x`）], bg: white, c: okcol)
  line((2.96, 0.88), (3.24, 0.88), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((6.08, 0.88), (6.36, 0.88), stroke: 0.8pt + okcol, mark: arrow(okcol))

  // 右下框: 无分支化的适用前提与反例边界
  unit(draw, (9.56, 0.04), (W, 4.42),
    align(center)[#small(text(fill: gold)[*无分支编程三大适用边界*]) \
      #tiny[*① 盈亏平衡门槛* \ 未命中路径白算代价低于 \ 期望冲刷惩罚 $p_"mis" P_"flush"$ \
      *② 高规律分支保留跳转* \ 排序数据准确率超 99% \ 原生分支 `2.08` 拍优于 `cmov` \
      *③ 严防异常陷阱* \ 无条件求值严禁空指针解引 \ 数组越界或零除硬件异常]],
    bg: gold.lighten(93%), c: gold, w: 0.85pt)
})
