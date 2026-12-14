// 第 5 步：便笺按存储体划分。每行多留几个元素，列地址落在哪个存储体就跟着挪几格。
// 为了画得下，图里画 8 个存储体、8 行 8 列；冲突路数与拍数由 ../code/g5.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.42
  // 一块便笺：行宽 8+pad，格子里写它落在第几个存储体，高亮第 col 列
  let tile(ox, pad, col, name, tag) = {
    content((ox + 4 * cw, 3.95), anchor: "south", small(name))
    for r in range(8) {
      for c in range(8) {
        let b = calc.rem(r * (8 + pad) + c, 8)
        let on = c == col
        rect((ox + c * cw, 3.5 - r * 0.38), (ox + c * cw + cw - 0.04, 3.5 - r * 0.38 + 0.34),
          stroke: 0.35pt + if on { accent.darken(15%) } else { luma(205) },
          fill: if on { accent.lighten(72%) } else { white })
        content((ox + c * cw + (cw - 0.04) / 2, 3.5 - r * 0.38 + 0.17), tiny[#b])
      }
    }
    content((ox + 4 * cw, 0.34), anchor: "north", tiny(tag))
  }
  tile(0.0, 0, 3, [每行 8 个元素], [第 3 列全在 3 号存储体\ 8 路冲突，8 拍])
  tile(4.3, 1, 3, [每行多留 1 个], [第 3 列落在 8 个存储体上\ 无冲突，1 拍])
  tile(8.6, 2, 3, [每行多留 2 个], [第 3 列占 4 个存储体\ 二路冲突，2 拍])
  content((0.0, -0.45), anchor: "north-west", small[
    格子里的数是这个元素落在第几个存储体。真的跑起来是 32 个存储体、32 行 32 列：\
    不填充时按列读一次要 32 拍，整层被拖掉 65536 拍；\
    每行多留一个元素就回到 1 拍。])
})
