// 5.2.5 随机数据分支预测失败冲刷流水线对比无分支条件传送谓词化执行。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 泳道 1: 随机条件分支
  rect((0, 5.25), (16.80, 7.60), radius: 0.14, fill: bad.lighten(95%), stroke: 0.85pt + bad)
  content((0.36, 7.18), anchor: "west", small(text(fill: bad)[1. 随机数据条件跳转（预测错误率约 50%，阻断向量化）]))
  boxnode(draw, (0.36, 5.55), (3.76, 6.75), tiny[取指并投机预测分支], bg: white, c: bad)
  boxnode(draw, (4.20, 5.55), (7.60, 6.75), tiny[执行级比较揭晓误判], bg: bad.lighten(86%), c: bad)
  boxnode(draw, (8.04, 5.55), (12.64, 6.75), tiny[冲刷重排序缓冲（约 16 拍惩罚）], bg: bad.lighten(78%), c: bad)
  boxnode(draw, (13.08, 5.55), (16.44, 6.75), tiny[重取指令，CPE = 10.00], bg: white, c: bad)
  line((3.76, 6.15), (4.20, 6.15), stroke: 0.85pt + bad, mark: arrow(bad))
  line((7.60, 6.15), (8.04, 6.15), stroke: 0.85pt + bad, mark: arrow(bad))
  line((12.64, 6.15), (13.08, 6.15), stroke: 0.85pt + bad, mark: arrow(bad))

  // 泳道 2: 标量 cmov
  rect((0, 2.68), (16.80, 5.02), radius: 0.14, fill: accent.lighten(94%), stroke: 0.85pt + accent)
  content((0.36, 4.60), anchor: "west", small(text(fill: accent)[2. 标量条件传送 `cmovg`（控制依赖转化为数据依赖）]))
  boxnode(draw, (0.36, 2.98), (5.36, 4.18), tiny[同算快路 1 拍与慢路 2 拍候选值], bg: white, c: accent)
  boxnode(draw, (5.90, 2.98), (10.90, 4.18), tiny[标志位控制 `cmovg` 选值（0.5 拍）], bg: accent.lighten(84%), c: accent)
  boxnode(draw, (11.44, 2.98), (16.44, 4.18), tiny[零冲刷气泡，CPE = 3.50], bg: white, c: accent)
  line((5.36, 3.58), (5.90, 3.58), stroke: 0.85pt + accent, mark: arrow(accent))
  line((10.90, 3.58), (11.44, 3.58), stroke: 0.85pt + accent, mark: arrow(accent))

  // 泳道 3: 八路 SIMD 掩码谓词化
  rect((0, 0.10), (16.80, 2.45), radius: 0.14, fill: okcol.lighten(94%), stroke: 0.85pt + okcol)
  content((0.36, 2.02), anchor: "west", small(text(fill: okcol)[3. 八路向量掩码谓词化（须满足白算门槛且两路无除零越界异常）]))
  boxnode(draw, (0.36, 0.40), (5.36, 1.60), tiny[`vcmpgtpd` 生成 8 道布尔掩码], bg: white, c: okcol)
  boxnode(draw, (5.90, 0.40), (10.90, 1.60), tiny[同算两路向量并用 `vblendvpd` 拼合], bg: okcol.lighten(84%), c: okcol)
  boxnode(draw, (11.44, 0.40), (16.44, 1.60), tiny[CPE = 0.4375（提速 22.9 倍）], bg: white, c: okcol)
  line((5.36, 1.00), (5.90, 1.00), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((10.90, 1.00), (11.44, 1.00), stroke: 0.85pt + okcol, mark: arrow(okcol))
})
