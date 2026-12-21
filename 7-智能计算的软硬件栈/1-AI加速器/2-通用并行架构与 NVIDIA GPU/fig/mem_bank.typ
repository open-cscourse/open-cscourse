// 全局内存合并访存事务映射（左）与共享内存 32 存储体冲突及填充错位网格（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：合并访存步长对比（条形图清晰无拥挤）
  content((2.65, 4.15), small[*全局显存跨步访问与 128 B 事务效率*])
  let rows = (
    ([步长 1（合并）], 1, 100.0, c_comp),
    ([步长 2], 2, 50.0, c_mem),
    ([步长 4], 4, 25.0, c_ctrl),
    ([步长 32（跨行）], 32, 3.1, c_ctrl),
  )
  for (i, (lbl, tx, eff, col)) in rows.enumerate() {
    let y = 3.12 - i * 0.8
    content((1.95, y + 0.24), anchor: "east", tiny(lbl))
    let w = calc.max(0.14, eff / 100.0 * 2.55)
    rect((2.1, y), (2.1 + w, y + 0.46), fill: col.lighten(30%), stroke: 0.7pt + col)
    content((2.1 + w + 0.14, y + 0.24), anchor: "west", tiny[#tx 事务（#eff%）])
  }
  content((2.85, 0.3), tiny[32 线程各取 4 B，硬件按 128 B 缓存行计价])

  line((6.35, 0.2), (6.35, 4.25), stroke: (paint: luma(195), thickness: 0.7pt, dash: "dashed"))

  // 右侧：4x4 缩略存储体矩阵直观展示 ldm=32 同列撞 0 号体 vs ldm=33 对角散开
  let rx = 6.85
  content((rx + 2.8, 4.15), small[*共享内存存储体映射（按列读取）*])
  // 子图 A：行宽 32（全落 B0）
  content((rx + 1.25, 3.55), tiny(text(fill: c_ctrl)[*行宽 32（32 路冲突）*]))
  for r in range(4) {
    for c in range(4) {
      let x = rx + c * 0.62
      let y = 2.85 - r * 0.54
      let hit = c == 0
      rect((x, y), (x + 0.56, y + 0.46), radius: 0.04,
        fill: if hit { c_ctrl.lighten(35%) } else { luma(242) }, stroke: 0.55pt + if hit { c_ctrl } else { luma(180) })
      content((x + 0.28, y + 0.23), tiny[B#c])
    }
  }
  content((rx + 1.25, 0.82), tiny[全列同落 B0，串行 32 拍])

  // 子图 B：行宽 33（填充 1 字错开）
  let rx2 = rx + 3.05
  content((rx2 + 1.25, 3.55), tiny(text(fill: c_comp)[*行宽 33（零冲突）*]))
  for r in range(4) {
    for c in range(4) {
      let x = rx2 + c * 0.62
      let y = 2.85 - r * 0.54
      let b = calc.rem(r + c, 4)
      let hit = c == 0
      rect((x, y), (x + 0.56, y + 0.46), radius: 0.04,
        fill: if hit { c_comp.lighten(35%) } else { luma(242) }, stroke: 0.55pt + if hit { c_comp } else { luma(180) })
      content((x + 0.28, y + 0.23), tiny[B#b])
    }
  }
  content((rx2 + 1.25, 0.82), tiny[各落不同体，1 拍完成])
  content((rx + 2.8, 0.3), tiny[新一代硬件将异或换址内置于 TMA 搬运引擎])
})
