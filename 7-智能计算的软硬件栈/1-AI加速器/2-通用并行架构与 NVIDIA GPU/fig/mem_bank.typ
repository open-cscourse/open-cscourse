// 全局内存合并访存事务数（左）与共享内存 32 存储体冲突消除（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((2.6, 3.7), small[*全局内存跨步访问与事务数*])
  let rows = (
    ([步长 1（合并）], 1, 100.0, c_comp),
    ([步长 2], 2, 50.0, c_mem),
    ([步长 4], 4, 25.0, c_ctrl),
    ([步长 32（最差）], 32, 3.1, c_ctrl),
  )
  for (i, (lbl, tx, eff, col)) in rows.enumerate() {
    let y = 2.75 - i * 0.75
    content((1.85, y + 0.22), anchor: "east", tiny(lbl))
    let w = calc.max(0.12, eff / 100.0 * 2.8)
    rect((2.0, y), (2.0 + w, y + 0.44), fill: col.lighten(30%), stroke: 0.6pt + col)
    content((2.0 + w + 0.14, y + 0.22), anchor: "west", tiny[#tx 事务（#eff%）])
  }

  let rx = 6.8
  content((rx + 2.5, 3.7), small[*共享内存 32 存储体访问对照*])
  box_role(draw, (rx, 2.25), (rx + 5.0, 3.2), align(center)[#tiny[*行宽 32（按列访问同落 0 号体）*] \ #tiny[32 路存储体冲突，端口串行 32 拍]], role: c_ctrl)
  box_role(draw, (rx, 0.9), (rx + 5.0, 1.85), align(center)[#tiny[*行宽 33（填充 1 字错开存储体）*] \ #tiny[32 线程散至 32 个存储体，1 拍完成]], role: c_comp)
  content((rx + 2.5, 0.45), tiny[新一代硬件将换址模式内置于 TMA 搬运引擎])
})
