// 7.4.1 四维特征图在 NCHW、NHWC 与分形分块 NC1HWC0 下的一维物理内存落位
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  let tones = ("blue", "orange", "green", "grey")

  // 顶部：4 个 2x2 通道平面 (N=1, C=4, H=2, W=2)
  rect((0, 5.20), (17.2, 7.60), radius: 0.14, fill: bg_grey, stroke: 0.85pt + c_grey)
  content((0.40, 6.40), anchor: "west",
    align(left)[逻辑特征图\ #small[$N=1, C=4$\ $H=2, W=2$]])

  for c in range(4) {
    let gx = 3.75 + c * 3.32
    content((gx + 1.22, 7.22), anchor: "center", small[通道 $c = #c$])
    for h in range(2) {
      for w in range(2) {
        let x0 = gx + w * 1.26
        let y0 = 6.24 - h * 0.76
        box_node(draw, (x0, y0), (x0 + 1.18, y0 + 0.68),
          tiny[$c_#c (#h,#w)$], tone: tones.at(c))
      }
    }
  }

  // 一维物理地址标尺 0 .. 15
  let xs = 3.85
  let cw = 0.825
  content((1.85, 4.72), anchor: "center", small[一维物理偏移地址])
  for idx in range(16) {
    content((xs + idx * cw + cw / 2, 4.72), anchor: "center", tiny[#idx])
  }

  // 1. NCHW
  box_node(draw, (0, 3.32), (3.62, 4.38),
    small[NCHW 平面排布\ #tiny[同通道空间连续]], tone: "grey", bg: white)
  for c in range(4) {
    for h in range(2) {
      for w in range(2) {
        let idx = c * 4 + h * 2 + w
        let x0 = xs + idx * cw
        box_node(draw, (x0, 3.38), (x0 + cw - 0.06, 4.32),
          tiny[$c_#c$\ $(#h,#w)$], tone: tones.at(c))
      }
    }
  }

  // 2. NHWC
  box_node(draw, (0, 1.92), (3.62, 2.98),
    small[NHWC 交错排布\ #tiny[同像素全通道连续]], tone: "grey", bg: white)
  for h in range(2) {
    for w in range(2) {
      for c in range(4) {
        let idx = (h * 2 + w) * 4 + c
        let x0 = xs + idx * cw
        box_node(draw, (x0, 1.98), (x0 + cw - 0.06, 2.92),
          tiny[$c_#c$\ $(#h,#w)$], tone: tones.at(c))
      }
    }
  }

  // 3. NC1HWC0 (C1=2, C0=2)
  box_node(draw, (0, 0.45), (3.62, 1.55),
    small[NC1HWC0 分形块\ #tiny[$C_1=2, C_0=2$ 定长对齐]], tone: "blue")
  for c1 in range(2) {
    let gs = xs + c1 * 8 * cw
    rect((gs - 0.03, 0.36), (gs + 8 * cw - 0.03, 1.64), radius: 0.08, fill: none,
      stroke: (paint: c_blue, thickness: 0.85pt, dash: "dashed"))
    for h in range(2) {
      for w in range(2) {
        for c0 in range(2) {
          let c = c1 * 2 + c0
          let idx = c1 * 8 + (h * 2 + w) * 2 + c0
          let x0 = xs + idx * cw
          box_node(draw, (x0, 0.50), (x0 + cw - 0.06, 1.48),
            tiny[$c_#c$\ $(#h,#w)$], tone: tones.at(c))
        }
      }
    }
  }
  content((xs + 4 * cw, 0.02), anchor: "center", tiny(text(fill: c_blue)[通道组 $c_1 = 0$（内层紧挨 $C_0=2$ 通道）]))
  content((xs + 12 * cw, 0.02), anchor: "center", tiny(text(fill: c_blue)[通道组 $c_1 = 1$（外层紧接相邻空间像素）]))
})
