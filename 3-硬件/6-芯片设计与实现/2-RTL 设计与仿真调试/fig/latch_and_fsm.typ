#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.25), (8.35, 8.20), radius: 0.14, fill: bad.lighten(94%), stroke: 0.8pt + bad)
  content((4.17, 7.75), anchor: "center", text(fill: bad)[遗漏分支综合出意外锁存器])

  boxnode(draw, (0.45, 4.65), (7.90, 7.25),
    [`if (en) y = a;` 缺 `else`\ #small[被迫插入电平透明锁存器\ 高电平毛刺直穿并恶化时序]],
    bg: white, c: bad)

  rect((8.85, 4.25), (17.20, 8.20), radius: 0.14, fill: okcol.lighten(93%), stroke: 0.8pt + okcol)
  content((13.02, 7.75), anchor: "center", text(fill: okcol)[全分支默认综合为纯多路器])

  boxnode(draw, (9.30, 4.65), (16.75, 7.25),
    [`always_comb` 首行赋初值\ #small[全路径完备映射为纯多路网\ 根除电平锁存与组合环]],
    bg: white, c: okcol)

  rect((0, 0.15), (8.35, 3.85), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((4.17, 3.42), anchor: "center", [三段式有限状态机])

  boxnode(draw, (0.35, 0.60), (2.65, 2.85),
    [现态寄存\ #tiny[`state_q`\ 时序更新]],
    bg: accent.lighten(90%), c: accent)
  boxnode(draw, (3.05, 0.60), (5.35, 2.85),
    [次态译码\ #tiny[`state_d`\ 组合逻辑]],
    bg: white, c: ink)
  boxnode(draw, (5.75, 0.60), (8.00, 2.85),
    [输出打拍\ #tiny[`out_q`\ 滤除毛刺]],
    bg: okcol.lighten(90%), c: okcol)

  line((2.65, 1.72), (3.05, 1.72), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.35, 1.72), (5.75, 1.72), stroke: 0.8pt + okcol, mark: arrow(okcol))

  rect((8.85, 0.15), (17.20, 3.85), radius: 0.14, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((13.02, 3.42), anchor: "center", [异步复位同步释放器])

  boxnode(draw, (9.20, 0.60), (11.15, 2.85),
    [恒高源\ #tiny[`1'b1`]],
    bg: white, c: ink)
  boxnode(draw, (11.55, 0.60), (13.95, 2.85),
    [首级触发\ #tiny[`arst_n` 清零]],
    bg: bad.lighten(92%), c: bad)
  boxnode(draw, (14.35, 0.60), (16.85, 2.85),
    [次级触发\ #tiny[`sync_rst_n`\ 同步释放]],
    bg: okcol.lighten(90%), c: okcol)

  line((11.15, 1.72), (11.55, 1.72), stroke: 0.8pt + ink, mark: arrow(ink))
  line((13.95, 1.72), (14.35, 1.72), stroke: 0.8pt + bad, mark: arrow(bad))
})
