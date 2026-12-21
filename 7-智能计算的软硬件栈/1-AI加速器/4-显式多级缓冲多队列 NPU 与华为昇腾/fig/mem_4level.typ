// 达芬奇四级显式存储带宽阶梯（左，Hot Chips 31）与 L0C vs TPU 累加器容量底线对照（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((3.2, 4.1), small[*四级显式存储逐级跨越 2000 倍带宽差距*])
  let lvls = (
    ([L0A / L0B / L0C（Cube 直供）], [1],        3.2, c_comp),
    ([L1 缓冲（核内复用）],          [1 / 10],   2.35, c_mem),
    ([L2 缓冲（32 MB 全片共享）],    [1 / 100],  1.5, c_mem),
    ([片外 HBM（1.2 TB/s）],         [1 / 2000], 0.65, c_inter),
  )
  for (i, (lbl, ratio, w, col)) in lvls.enumerate() {
    let y = 3.05 - i * 0.8
    content((3.15, y + 0.24), anchor: "east", tiny(lbl))
    rect((3.3, y), (3.3 + w, y + 0.46), fill: col.lighten(30%), stroke: 0.7pt + col)
    content((3.3 + w + 0.16, y + 0.24), anchor: "west", tiny[*#ratio*])
  }
  content((3.5, 0.28), tiny[L1→L0A（8192 位）比 L1→L0B（2048 位）宽 4 倍，契合激活高频替换])

  line((7.55, 0.2), (7.55, 4.2), stroke: (paint: luma(195), thickness: 0.7pt, dash: "dashed"))

  let rx = 7.95
  content((rx + 2.35, 4.1), small[*累加存储的同一条物理底线*])
  box_role(draw, (rx, 2.42), (rx + 4.7, 3.55), align(center)[#tiny[*达芬奇 L0C（256 KB）*] \ #tiny[每拍流出 1 KB（16×16 FP32）] \ #tiny[留 256 拍产出，覆写 256×256 分块]], role: c_comp, w: 0.8pt)
  box_role(draw, (rx, 0.95), (rx + 4.7, 2.08), align(center)[#tiny[*TPU v1 累加器（4 MiB）*] \ #tiny[每拍流出 1 KB（256 个 FP32）] \ #tiny[留 4096 拍产出，覆写双缓冲 2048 批]], role: c_ctrl, w: 0.8pt)
  content((rx + 2.35, 0.35), tiny[容量相差 16 倍，均守住 FP32 部分和不出片])
})
