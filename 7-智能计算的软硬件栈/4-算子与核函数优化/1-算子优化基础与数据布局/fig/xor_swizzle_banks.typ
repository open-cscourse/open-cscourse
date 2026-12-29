// 7.4.1 共享内存朴素线性布局冲突对比按位异或混洗（Swizzle）对角散落
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  let cw = 1.12
  let ch = 0.76
  let gy = 4.65

  // 左面板：朴素线性布局 bank = col
  rect((0, 2.00), (8.10, 6.60), radius: 0.16, fill: bg_orange.lighten(50%), stroke: 0.85pt + c_orange)
  content((4.05, 6.18), anchor: "center",
    small(text(fill: c_orange)[朴素行主序（按列读逻辑第 0 列触发 4 路冲突）]))

  let gx1 = 1.85
  for r in range(4) {
    content((1.05, gy - r * ch + ch / 2 - 0.05), anchor: "center", tiny[行 #r])
    for c in range(4) {
      let is_c0 = (c == 0)
      box_node(draw,
        (gx1 + c * cw, gy - r * ch),
        (gx1 + (c + 1) * cw - 0.10, gy - r * ch + ch - 0.10),
        small[B#c],
        tone: if is_c0 { "orange" } else { "grey" },
        bg: if is_c0 { bg_orange } else { white },
        w: if is_c0 { 1.2pt } else { 0.75pt })
    }
  }
  content((4.05, 2.40), anchor: "center",
    tiny(text(fill: c_orange)[4 条线程同拍争抢存储体 B0，拆成 4 拍串行]))

  // 右面板：按位异或混洗 bank = col ^ row
  rect((8.60, 2.00), (16.70, 6.60), radius: 0.16, fill: bg_green.lighten(50%), stroke: 0.85pt + c_green)
  content((12.65, 6.18), anchor: "center",
    small(text(fill: c_green)[异或混洗 `phys = col ^ row`（对角散落零冲突）]))

  let gx2 = 10.45
  for r in range(4) {
    content((9.65, gy - r * ch + ch / 2 - 0.05), anchor: "center", tiny[行 #r])
    for phys_b in range(4) {
      let is_logic_c0 = (phys_b == r)
      box_node(draw,
        (gx2 + phys_b * cw, gy - r * ch),
        (gx2 + (phys_b + 1) * cw - 0.10, gy - r * ch + ch - 0.10),
        small[B#phys_b],
        tone: if is_logic_c0 { "green" } else { "grey" },
        bg: if is_logic_c0 { bg_green } else { white },
        w: if is_logic_c0 { 1.2pt } else { 0.75pt })
    }
  }
  content((12.65, 2.40), anchor: "center",
    tiny(text(fill: c_green)[逻辑第 0 列分散命中 B0 至 B3，单拍并行完成]))

  // 底部：参数化位域变换公式框
  box_node(draw, (0, 0.15), (16.70, 1.62),
    [参数化异或双射 $"Swizzle"_(B, M, S)(a) = a xor ((a >> S) op("&") ((2^B - 1) << M))$\
     #small[保持最低 $M$ 位连续以对齐 128 位向量读写，零额外填充字节消除行列双向冲突]],
    tone: "blue")
})
