// GPU 存储与片间互连三级带宽阶梯（A100 规格）及 NVSwitch 全互连与机架级超节点拓扑。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((2.85, 4.05), small[*A100 三级带宽阶梯（数量级断层）*])
  let tiers = (
    ([片外 HBM2 显存], 1555, 3.4, c_mem),
    ([第 3 代 NVLink（双向）], 600, 2.25, c_comp),
    ([PCIe 4.0 ×16（双向）], 63, 0.58, c_ctrl),
  )
  for (i, (lbl, bw, w, col)) in tiers.enumerate() {
    let y = 2.85 - i * 1.0
    content((2.35, y + 0.28), anchor: "east", tiny(lbl))
    rect((2.5, y), (2.5 + w, y + 0.54), fill: col.lighten(30%), stroke: 0.75pt + col)
    content((2.5 + w + 0.16, y + 0.28), anchor: "west", tiny[*#bw GB/s*])
  }
  content((3.2, 0.35), tiny[PCIe 带宽不足 HBM 的 1/20，张量并行必须走专用 NVLink])

  line((7.15, 0.2), (7.15, 4.15), stroke: (paint: luma(195), thickness: 0.7pt, dash: "dashed"))

  let rx = 7.6
  content((rx + 2.4, 4.05), small[*NVSwitch 全互连与机架级超节点*])
  for i in range(4) {
    let x = rx + i * 1.24
    box_role(draw, (x, 2.85), (x + 1.0, 3.48), tiny[*GPU #i*], role: c_comp, w: 0.75pt)
    for j in range(2) {
      let sx = rx + 1.15 + j * 2.5
      line((x + 0.5, 2.85), (sx, 2.18), stroke: 0.65pt + c_inter)
    }
  }
  box_role(draw, (rx, 1.5), (rx + 4.8, 2.18), tiny[*NVSwitch 全互连交换织网（无阻塞点对点）*], role: c_ctrl, w: 0.8pt)
  line((rx + 2.4, 1.5), (rx + 2.4, 1.08), stroke: 0.9pt + c_inter, mark: arrow(c_inter))
  box_role(draw, (rx, 0.35), (rx + 4.8, 1.06), tiny[机架级铜背板超节点（如 NVL72 统一 72 卡域）], role: c_inter, dashed: true)
})
