// 第 1、2 步：同一个线程束在两种下标接法下摸到的地址。左边把行下标接在 threadIdx.x 上，
// 一条取 A 的指令散在 32 行上；右边只把行列两个下标换一下，A 变成广播、B 变成 32 个相邻
// 元素。图里画 8 条通道、8×8 的矩阵，事务数按 32 条通道实测，见 ../code/c1.c 与 c2.c。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.34
  // 一个矩阵：hit(r, c) 为真的格子被这条指令摸到
  let mat(ox, oy, name, hit, col) = {
    content((ox + 4 * cw, oy + 8 * cw + 0.1), anchor: "south", tiny(name))
    for r in range(8) {
      for c in range(8) {
        let on = hit(r, c)
        rect((ox + c * cw, oy + (7 - r) * cw), (ox + c * cw + cw - 0.03,
          oy + (7 - r) * cw + cw - 0.03),
          stroke: 0.3pt + if on { col.darken(10%) } else { luma(210) },
          fill: if on { col.lighten(62%) } else { white })
      }
    }
  }
  let panel(ox, title, code, ha, hb, ca, cb, tag) = {
    content((ox + 2.9, 5.0), anchor: "south", small(title))
    content((ox + 2.9, 4.8), anchor: "north", tiny(raw(code, lang: "c")))
    mat(ox, 0.9, [A（行主序）], ha, if ca == 32 { warn } else { accent })
    mat(ox + 3.2, 0.9, [B（行主序）], hb, if cb == 32 { warn } else { accent })
    content((ox + 1.36, 0.75), anchor: "north", tiny[#ca 个事务])
    content((ox + 4.56, 0.75), anchor: "north", tiny[#cb 个事务])
    content((ox + 2.9, 0.25), anchor: "north", tiny(tag))
  }
  panel(0, [行下标接在 `threadIdx.x` 上], "row = bIdx.x*bDim.x + tIdx.x;
col = bIdx.y*bDim.y + tIdx.y;",
    (r, c) => c == 2, (r, c) => r == 2 and c == 3, 32, 1,
    [一次迭代 33 个事务，整层 2162688 个])
  line((6.1, 2.4), (6.7, 2.4), stroke: 0.9pt + ink, mark: arrow(ink))
  content((6.4, 2.5), anchor: "south", tiny[换个接法])
  panel(6.9, [行下标改接在 `threadIdx.y` 上], "row = bIdx.y*bDim.y + tIdx.y;
col = bIdx.x*bDim.x + tIdx.x;",
    (r, c) => r == 2 and c == 2, (r, c) => r == 2, 1, 4,
    [一次迭代 5 个事务，整层 327680 个])
})
