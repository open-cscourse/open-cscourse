// Fig 1: Tag/Set-Index/Offset slicing & 4-way lookup.
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.0

  content((W / 2, 6.45), anchor: "center", text(fill: accent)[*32 位物理地址切分（2 KiB 4 路 L1D，64 B 块，8 组）*])

  unit(draw, (1.2, 5.25), (7.6, 6.10),
    [*Tag（23 位，`[31:9]`）*\ #tiny[`addr >> 9`]],
    new: true, w: 0.85pt)
  unit(draw, (7.6, 5.25), (10.4, 6.10),
    [*Index（3 位）*\ #tiny[`[8:6]` 选 8 组]],
    bg: warn.lighten(90%), c: warn, w: 0.85pt)
  unit(draw, (10.4, 5.25), (12.8, 6.10),
    [*Offset（6 位）*\ #tiny[`[5:0]` 64 B]],
    bg: grey.lighten(25%), c: ink, w: 0.85pt)

  rect((0.3, 1.85), (7.4, 4.55), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((3.85, 4.24), anchor: "center", small[*组阵列（Set 0 .. Set 7，每组 4 路）*])

  let cols = ("Way 0", "Way 1", "Way 2", "Way 3")
  for i in range(4) {
    let x0 = 0.55 + i * 1.66
    unit(draw, (x0, 3.25), (x0 + 1.54, 3.92), tiny[#cols.at(i)\ `V D Tag`], bg: white, c: ink, w: 0.65pt)
    unit(draw, (x0, 2.38), (x0 + 1.54, 3.08), tiny[*Set s*\ `V D Tag`], bg: warn.lighten(90%), c: warn, w: 0.8pt)
  }
  content((3.85, 2.08), anchor: "center", tiny[Index 选中目标组 `sets[set_index]`])

  rect((8.0, 1.85), (13.7, 4.55), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((10.85, 4.24), anchor: "center", text(fill: accent)[*4 路并行比较与选通*])

  unit(draw, (8.35, 3.08), (13.35, 3.90),
    tiny[*4 路并行比较器（Way 0..3）*\ `line.valid && line.tag == tag`],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (8.35, 2.05), (10.75, 2.82),
    tiny[*命中 Hit*\ 按 Offset 取数],
    bg: ok.lighten(88%), c: ok, w: 0.8pt)

  unit(draw, (11.00, 2.05), (13.35, 2.82),
    tiny[*缺失 Miss*\ 替换并填充],
    bg: warn.lighten(88%), c: warn, w: 0.8pt)

  line((9.0, 5.25), (9.0, 4.82), (3.85, 4.82), (3.85, 4.55), stroke: 0.85pt + warn, mark: arrow(warn))
  line((4.4, 5.25), (4.4, 4.96), (10.85, 4.96), (10.85, 3.90), stroke: 0.85pt + accent, mark: arrow(accent))
  line((7.4, 2.75), (8.35, 3.45), stroke: 0.8pt + ink, mark: arrow(ink))
  line((10.1, 3.08), (9.55, 2.82), stroke: 0.8pt + ok, mark: arrow(ok))
  line((11.6, 3.08), (12.15, 2.82), stroke: 0.8pt + warn, mark: arrow(warn))
  line((11.6, 5.25), (11.6, 4.70), (13.85, 4.70), (13.85, 1.35), (9.55, 1.35), (9.55, 2.05),
    stroke: (paint: ink, thickness: 0.75pt, dash: "dashed"), mark: arrow(ink))

  content((W / 2, 0.72), anchor: "center",
    small[相邻 64 B 共用同一缓存块；Index 周期为 512 B，512 B 步长将全部落入同组])
})
