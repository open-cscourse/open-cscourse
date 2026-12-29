#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Multi-voltage Level Shifters under UPF
  rect((0, 0), (7.9, 7.4), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((3.95, 7.00), anchor: "center", [多电压域跨压电平转换（UPF）])

  box_node(draw, (0.3, 4.90), (2.7, 6.35),
    tiny[大核域\ CPU_BIG\ 0.90 V], bg: bad.lighten(90%), c: bad)
  box_node(draw, (3.15, 4.90), (5.25, 6.35),
    tiny[H2L 降压\ 电平转换], bg: warm.lighten(88%), c: warm)
  line((2.7, 5.62), (3.15, 5.62), stroke: 0.8pt + bad, mark: arrow(bad))
  line((5.25, 5.62), (5.7, 5.62), stroke: 0.8pt + warm, mark: arrow(warm))

  box_node(draw, (0.3, 2.70), (2.7, 4.15),
    tiny[近阈值域\ NPU_NTC\ 0.50 V], bg: accent.lighten(90%), c: accent)
  box_node(draw, (3.15, 2.70), (5.25, 4.15),
    tiny[L2H 双轨\ 升压转换], bg: warm.lighten(88%), c: warm)
  line((2.7, 3.42), (3.15, 3.42), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.25, 3.42), (5.7, 3.42), stroke: 0.8pt + warm, mark: arrow(warm))

  box_node(draw, (5.7, 2.70), (7.6, 6.35),
    tiny[常开域\ AON_PMC\ 0.75 V], bg: okcol.lighten(90%), c: okcol)

  box_node(draw, (0.3, 0.35), (7.6, 2.15),
    small[UPF 状态表自动插入转换单元\ #tiny[防止低压驱高压 PMOS 半导通漏电]],
    bg: white, c: ink)

  // Right panel: OS + PMC Sleep State Machine
  rect((8.3, 0), (17.6, 7.4), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((12.95, 7.00), anchor: "center", [软硬件休眠与断电状态机])

  box_node(draw, (8.7, 5.25), (16.2, 6.45),
    small[C0 活跃态：P-state 动态调频调压],
    bg: white, c: accent)

  line((12.45, 5.25), (12.45, 4.65), stroke: 0.85pt + accent, mark: arrow(accent))

  box_node(draw, (8.7, 3.45), (16.2, 4.62),
    small[C1 浅休眠：门控时钟，单拍零丢失唤醒],
    bg: accent.lighten(90%), c: accent)

  line((12.45, 3.45), (12.45, 2.45), stroke: 0.85pt + bad, mark: arrow(bad))
  content((12.60, 2.95), anchor: "west", tiny(text(fill: bad)[空闲 > 盈亏平衡（1.6~2.0 ms）]))

  box_node(draw, (8.7, 0.35), (16.2, 2.42),
    small[C6 深度断电态（PMC 四步握手）\
      #tiny[1. 停钟  2. ISO 钳位  3. RFF 保存  4. 关开关\
      （唤醒按逆序分段合开关恢复）]],
    bg: okcol.lighten(91%), c: okcol)

  line((16.2, 1.38), (17.15, 1.38), (17.15, 5.85), (16.2, 5.85),
    stroke: 0.85pt + okcol, mark: arrow(okcol))
})
