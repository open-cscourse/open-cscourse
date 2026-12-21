// GPU 存储与片间互连三级带宽阶梯（A100 规格）及 NVSwitch/NVL72 超节点扩展域。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：三级带宽阶梯（对数比例）
  content((2.8, 3.7), small[*A100 三级带宽阶梯*])
  let tiers = (
    ([片外 HBM2 显存], 1555, 4.4, c_mem),
    ([第 3 代 NVLink（双向）], 600, 3.0, c_comp),
    ([PCIe 4.0 ×16（双向）], 63, 0.9, c_ctrl),
  )
  for (i, (lbl, bw, w, col)) in tiers.enumerate() {
    let y = 2.6 - i * 0.95
    content((2.3, y + 0.25), anchor: "east", tiny(lbl))
    rect((2.45, y), (2.45 + w * 0.72, y + 0.5), fill: col.lighten(30%), stroke: 0.7pt + col)
    content((2.45 + w * 0.72 + 0.14, y + 0.25), anchor: "west", tiny[#bw GB/s])
  }

  // 右侧：NVSwitch 超节点拓扑
  let rx = 7.4
  content((rx + 2.3, 3.7), small[*NVSwitch 全互连与机架超节点*])
  for i in range(4) {
    let x = rx + i * 1.18
    box_role(draw, (x, 2.55), (x + 0.96, 3.18), tiny[GPU #i], role: c_comp, w: 0.7pt)
    line((x + 0.48, 2.55), (x + 0.48, 2.02), stroke: 0.8pt + c_inter)
  }
  box_role(draw, (rx, 1.38), (rx + 4.5, 2.02), tiny[*NVSwitch 全互连交换织网（高带宽统一域）*], role: c_ctrl)
  box_role(draw, (rx, 0.42), (rx + 4.5, 1.02), tiny[机架级铜背板超节点（如 NVL72 统一 72 卡）], role: c_inter, dashed: true)
  line((rx + 2.25, 1.38), (rx + 2.25, 1.02), stroke: 0.8pt + c_inter, mark: arrow(c_inter))
})
