// 图 4：线程块二维分组派发（L2 Tile Swizzling）提升二级缓存命中率。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：朴素行优先派发
  rect((0.0, 0.0), (8.2, 7.2), radius: 0.16, fill: gray_f, stroke: 0.85pt + red_s)
  content((4.1, 6.65), anchor: "center", text(weight: "bold", fill: red_s)[朴素行优先派发（单行细长条）])

  for r in range(4) {
    for c in range(4) {
      let x0 = 1.90 + c * 1.10
      let y0 = 5.35 - r * 0.65
      let act = (r == 0)
      rect((x0, y0), (x0 + 1.00, y0 + 0.55),
        fill: if act { red_f } else { white },
        stroke: 0.6pt + (if act { red_s } else { gray_s }))
      if act {
        content((x0 + 0.50, y0 + 0.275), anchor: "center", small[#str(c)])
      }
    }
  }

  card(draw, (0.55, 0.50), (7.65, 2.90),
    [$16$ 块并发波次铺在同 $1$ 行\
     需拉取 $1$ 行 $A$ 与 $16$ 列 $B$ 共 $17$ 带\
     二级缓存容量溢出引发重复驱逐],
    bg: white, stroke_c: red_s)

  // 右面板：group_m 二维分组派发
  rect((9.0, 0.0), (17.2, 7.2), radius: 0.16, fill: gray_f, stroke: 0.85pt + green_s)
  content((13.1, 6.65), anchor: "center", text(weight: "bold", fill: green_s)[二维分组派发（近似正方形块组）])

  let gmap = ((0, 0, "0"), (1, 0, "1"), (0, 1, "2"), (1, 1, "3"))
  for r in range(4) {
    for c in range(4) {
      let x0 = 10.90 + c * 1.10
      let y0 = 5.35 - r * 0.65
      let act = (r < 2 and c < 2)
      rect((x0, y0), (x0 + 1.00, y0 + 0.55),
        fill: if act { green_f } else { white },
        stroke: 0.6pt + (if act { green_s } else { gray_s }))
    }
  }
  for (r, c, lbl) in gmap {
    let x0 = 10.90 + c * 1.10
    let y0 = 5.35 - r * 0.65
    content((x0 + 0.50, y0 + 0.275), anchor: "center", small[#lbl])
  }

  card(draw, (9.55, 0.50), (16.65, 2.90),
    [$16$ 块并发波次聚成 $4 times 4$ 方块\
     仅拉取 $4$ 行 $A$ 与 $4$ 列 $B$ 共 $8$ 带\
     跨块二级缓存输入复用率翻倍],
    bg: green_f, stroke_c: green_s)
})
