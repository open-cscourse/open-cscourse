#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((0.0, 6.20), anchor: "west", [*应用虚拟内存（每格 8 B 对齐槽位）*])

  let sw = 1.88
  let sgap = 0.14
  let slots = (
    (0, [左红区], [8 B], bad.lighten(88%), bad),
    (1, [载荷首槽], [0..7], ok_col.lighten(88%), ok_col),
    (2, [载荷次槽], [8..15], ok_col.lighten(88%), ok_col),
    (3, [尾部半槽], [前 4 B], rgb("#FFF3BF"), warn),
    (4, [右红区], [8 B], bad.lighten(88%), bad),
    (5, [隔离废块], [已释放], rgb("#F3D9FA"), rgb("#862E9C")),
  )

  for (i, t1, t2, bg_c, st_c) in slots {
    let x0 = i * (sw + sgap)
    box_node(draw, (x0, 4.15), (x0 + sw, 5.75),
      [#small[*#t1* \ #t2]], bg: bg_c, c: st_c)
    let xm = x0 + sw / 2
    line((xm, 4.10), (xm, 2.75), stroke: 0.75pt + accent, mark: arrow(accent))
  }

  box_node(draw, (1.1, 3.12), (10.9, 3.75),
    [#small(text(fill: accent)[*八比一移位映射  `(Addr >> 3) + Offset`*])],
    bg: white, c: accent, w: 0.7pt)

  let shadows = (
    (0, [`0xFA`], [越界拦截], bad.lighten(88%), bad),
    (1, [`0x00`], [整槽放行], ok_col.lighten(88%), ok_col),
    (2, [`0x00`], [整槽放行], ok_col.lighten(88%), ok_col),
    (3, [`0x04`], [越 4 报错], rgb("#FFF3BF"), warn),
    (4, [`0xFA`], [越界拦截], bad.lighten(88%), bad),
    (5, [`0xFD`], [悬垂拦截], rgb("#F3D9FA"), rgb("#862E9C")),
  )

  for (i, code_s, desc, bg_c, st_c) in shadows {
    let x0 = i * (sw + sgap)
    box_node(draw, (x0, 1.05), (x0 + sw, 2.70),
      [#small[*#code_s* \ #desc]], bg: bg_c, c: st_c)
  }

  content((0.0, 0.45), anchor: "west", [*影子内存字节（每 1 B 编码对应 8 B 状态）*])

  // Right panel: compiler instrumentation check
  box_node(draw, (12.55, 1.05), (17.6, 5.75),
    [*访存前插桩校验* \
      #v(4pt)
      #small[`s == 0` 直接放行 \
        `s > 0` 查槽内偏移 \
        `0xFA` 拦缓冲区越界 \
        `0xFD` 拦释放后重用]],
    bg: accent.lighten(90%), c: accent, w: 0.95pt)
})
