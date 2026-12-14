// 第 4 步：A 列主序时，一个线程束从全局存储读到的是连续的一列，写进共享存储就是按列写。
// 左边是这次搬运，右边是同一次写在两种行宽下落在哪些存储体上。图里画 8 条通道、8 个存储体、
// 8 行 8 列；真的跑起来是 32 条通道、32 个存储体，拍数由 ../code/c4.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.4
  // 左：一次合并取数搬进共享存储的一列
  content((1.6, 3.6), anchor: "south", small[一个线程束的一次搬运])
  for l in range(8) {
    rect((l * cw, 2.7), (l * cw + cw - 0.04, 2.7 + 0.32),
      stroke: 0.4pt + accent.darken(10%), fill: accent.lighten(68%))
    content((l * cw + (cw - 0.04) / 2, 2.86), tiny[#l])
  }
  content((1.6, 3.12), anchor: "south", tiny[A 里连续的 8 个元素，1 个事务])
  for l in range(8) {
    line((l * cw + 0.18, 2.66), (1.0 + 0.18, 2.3), stroke: 0.3pt + luma(160))
  }
  for l in range(8) {
    rect((1.0, 1.9 - l * 0.22), (1.0 + cw - 0.04, 1.9 - l * 0.22 + 0.18),
      stroke: 0.4pt + warn, fill: warn.lighten(72%))
  }
  content((1.6, 1.3), anchor: "west", tiny[写进共享存储的\ 第 `threadIdx.y` 列])

  // 右：两种行宽下这一列落在哪些存储体上
  let tile(ox, pad, name, tag) = {
    content((ox + 4 * cw, 3.6), anchor: "south", small(name))
    for r in range(8) {
      for c in range(8) {
        let b = calc.rem(r * (8 + pad) + c, 8)
        let on = c == 3
        rect((ox + c * cw, 3.1 - r * 0.33), (ox + c * cw + cw - 0.04, 3.1 - r * 0.33 + 0.29),
          stroke: 0.35pt + if on { accent.darken(15%) } else { luma(205) },
          fill: if on { if pad == 0 { warn.lighten(72%) } else { accent.lighten(68%) } }
            else { white })
        content((ox + c * cw + (cw - 0.04) / 2, 3.1 - r * 0.33 + 0.145), tiny[#b])
      }
    }
    content((ox + 4 * cw, 0.45), anchor: "north", tiny(tag))
  }
  tile(3.9, 0, [行宽 = 存储体数], [第 3 列全落在 3 号存储体上\ 8 路冲突，一次写要 8 拍])
  tile(8.0, 1, [每行多留一个元素], [第 3 列散到 8 个存储体上\ 无冲突，一次写 1 拍])
  content((3.75, 2.55), anchor: "east", tiny[格子里的数是它\ 落在第几个存储体])
})
