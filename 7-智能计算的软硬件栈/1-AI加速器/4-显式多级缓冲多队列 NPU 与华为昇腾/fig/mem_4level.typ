// 达芬奇四级显式存储跨越两千倍带宽鸿沟（Hot Chips 31）与 L0C/TPU 累加器容量对照。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((3.1, 3.85), small[*四级片上存储逐级跨越 2000 倍带宽差距*])
  let lvls = (
    ([L0A / L0B / L0C（Cube 直供）], [1], 4.8, c_comp),
    ([L1 缓冲（核内分块复用）], [1 / 10], 3.5, c_mem),
    ([L2 缓冲（32 MB 跨核共享）], [1 / 100], 2.2, c_mem),
    ([片外 HBM（1.2 TB/s）], [1 / 2000], 0.9, c_inter),
  )
  for (i, (lbl, ratio, w, col)) in lvls.enumerate() {
    let y = 2.85 - i * 0.78
    content((3.2, y + 0.24), anchor: "east", tiny(lbl))
    rect((3.35, y), (3.35 + w * 0.65, y + 0.46), fill: col.lighten(30%), stroke: 0.7pt + col)
    content((3.35 + w * 0.65 + 0.14, y + 0.24), anchor: "west", tiny[#ratio])
  }

  let rx = 7.7
  content((rx + 2.3, 3.85), small[*累加存储的同一条底线*])
  box_role(draw, (rx, 2.2), (rx + 4.6, 3.3), align(center)[#tiny[*达芬奇 L0C（256 KB）*] \ #tiny[每拍 1 KB，留 256 拍产出\ 覆盖 256×256 FP32 输出块]], role: c_comp)
  box_role(draw, (rx, 0.8), (rx + 4.6, 1.9), align(center)[#tiny[*TPU v1 累加器（4 MiB）*] \ #tiny[每拍 1 KB，留 4096 拍产出\ 覆盖双缓冲 2048 批量流式]], role: c_ctrl)
  content((rx + 2.3, 0.3), tiny[容量差 16 倍，均守住部分和不出片底线])
})
