// 图7：检查点回滚时间轴与 Young-Daly 最优间隔 U 形损耗曲线
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：检查点回滚时间轴
  rect((0, 5.1), (17.8, 8.3), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.9, 7.88), anchor: "center", text(fill: accent)[大规模批处理检查点与故障回滚重算时间轴])

  boxnode(draw, (0.5, 5.95), (4.6, 7.2), small(text(fill: green)[有效训练间隔 $tau$]), bg: green_bg, c: green)
  boxnode(draw, (4.6, 5.95), (6.5, 7.2), tiny(text(fill: blue)[写快照\ $C_"ckpt"$]), bg: blue_bg, c: blue)
  boxnode(draw, (6.5, 5.95), (9.8, 7.2), small(text(fill: redc)[故障前白跑\ 期望 $tau \/ 2$]), bg: red_bg, c: redc)
  boxnode(draw, (9.8, 5.95), (12.4, 7.2), tiny(text(fill: orange)[隔离坏卡\ 加载旧快照]), bg: orange_bg, c: orange)
  boxnode(draw, (12.4, 5.95), (17.3, 7.2), small(text(fill: green)[重算增量后恢复推进]), bg: green_bg, c: green)

  content((8.9, 5.42), anchor: "center", small[$W(tau) = C_"ckpt" / tau + tau / (2 M), quad tau_"opt" = sqrt(2 C_"ckpt" M), quad W_min = sqrt(2 C_"ckpt" / M)$])

  // 下半部：U 形损耗曲线对比（M = 5 h = 300 min）
  rect((0, 0.0), (17.8, 4.6), radius: 0.14, fill: white, stroke: 0.75pt + accent)
  content((8.9, 4.2), anchor: "center", text(fill: accent)[万卡集群（$M = 5$ 小时）同步落盘对比异步内存快照损耗曲线])

  // 坐标系：x 轴 2.0 -> 12.2（tau），y 轴 0.75 -> 3.75（损耗率 W）
  line((2.0, 0.75), (12.2, 0.75), stroke: 0.8pt + slate, mark: arrow(slate))
  line((2.0, 0.75), (2.0, 3.85), stroke: 0.8pt + slate, mark: arrow(slate))
  content((11.6, 0.42), anchor: "center", tiny[检查点间隔 $tau$])
  content((1.15, 2.3), anchor: "center", tiny[总损耗\ $W(tau)$])

  // 同步落盘曲线 C=120s（橙色，高位，最优点在 x=6.2, y=2.25）
  bezier((2.6, 3.65), (6.2, 2.25), (3.4, 2.55), (4.8, 2.25), stroke: 1.35pt + orange)
  bezier((6.2, 2.25), (11.8, 3.45), (8.2, 2.28), (10.0, 2.85), stroke: 1.35pt + orange)
  circle((6.2, 2.25), radius: 0.09, fill: orange, stroke: 0.6pt + orange)
  content((6.2, 3.15), anchor: "center", tiny(text(fill: orange)[同步落盘 120 s\ 最优 34.6 分，损耗 11.55%]))

  // 异步内存快照曲线 C=3s（绿色，低位，最优点在 x=3.6, y=1.12）
  bezier((2.3, 2.05), (3.6, 1.12), (2.6, 1.25), (3.1, 1.12), stroke: 1.35pt + green)
  bezier((3.6, 1.12), (11.8, 2.55), (6.2, 1.2), (9.0, 1.85), stroke: 1.35pt + green)
  circle((3.6, 1.12), radius: 0.09, fill: green, stroke: 0.6pt + green)
  content((7.5, 1.35), anchor: "center", tiny(text(fill: green)[异步快照 3 s\ 最优 5.5 分，损耗 1.83%]))

  // 右侧汇总收益框
  boxnode(draw, (12.8, 0.75), (17.4, 3.65),
    small(text(fill: green)[异步快照跃升效果\ 有效算力比\ 88.5% 升至 98.2%\ 净赢回近千卡等效算力]),
    bg: green_bg, c: green)
})
