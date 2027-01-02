// 图 5：四个实验阶段在典型负载上的 CPI 分解实测对比。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 绘图参数：两组横向堆叠条形图（上：array_sum，下：branch_filter）
  // 比例尺：1.0 CPI = 4.6 cm
  let x_base = 3.15
  let scale_x = 4.60
  let bh = 0.44

  let draw_group(title, y_top, rows) = {
    content((x_base + 4.6, y_top + 0.42), anchor: "center", small(text(fill: ink)[*#title*]))
    for (idx, row) in rows.enumerate() {
      let (lbl, base_c, stall_c, flush_c, drain_c, total_s) = row
      let y = y_top - idx * 0.62
      content((x_base - 0.18, y), anchor: "east", tiny[#lbl])

      let x1 = x_base + base_c * scale_x
      let x2 = x1 + stall_c * scale_x
      let x3 = x2 + flush_c * scale_x
      let x4 = x3 + drain_c * scale_x

      rect((x_base, y - bh / 2), (x1, y + bh / 2), fill: accent.lighten(72%), stroke: 0.65pt + accent)
      if stall_c > 0.001 {
        rect((x1, y - bh / 2), (x2, y + bh / 2), fill: amber.lighten(70%), stroke: 0.65pt + amber)
      }
      if flush_c > 0.001 {
        rect((x2, y - bh / 2), (x3, y + bh / 2), fill: warn.lighten(74%), stroke: 0.65pt + warn)
      }
      rect((x3, y - bh / 2), (x4, y + bh / 2), fill: grey, stroke: 0.5pt + ink)

      content((x4 + 0.15, y), anchor: "west", tiny[*#total_s*])
    }
  }

  // 坐标网格线（0.0, 0.5, 1.0, 1.5, 2.0）
  for k in range(5) {
    let val = k * 0.5
    let gx = x_base + val * scale_x
    line((gx, 0.95), (gx, 6.75), stroke: (paint: grey.darken(20%), thickness: 0.45pt, dash: "dotted"))
    content((gx, 0.70), anchor: "center", tiny[#val])
  }
  content((x_base + 1.0 * scale_x, 0.35), anchor: "center", tiny[CPI（每条指令平均时钟周期，越低越优）])

  // 负载 1：array_sum (199 inst, drain = 4/199 = 0.020)
  draw_group("负载一：数组求和循环 array_sum（总加速 1.66 倍）", 6.20, (
    ("M1 仅停顿", 1.0, 128.0 / 199.0, 66.0 / 199.0, 4.0 / 199.0, "1.995"),
    ("M2 ALU 旁路", 1.0, 64.0 / 199.0, 66.0 / 199.0, 4.0 / 199.0, "1.673"),
    ("M3 载入互锁", 1.0, 32.0 / 199.0, 66.0 / 199.0, 4.0 / 199.0, "1.513"),
    ("M4 两位预测", 1.0, 32.0 / 199.0, 4.0 / 199.0, 4.0 / 199.0, "1.201"),
  ))

  // 负载 3：branch_filter (200 inst, drain = 4/200 = 0.020)
  draw_group("负载三：热分支过滤 branch_filter（总加速 1.63 倍）", 3.15, (
    ("M1 仅停顿", 1.0, 32.0 / 200.0, 122.0 / 200.0, 4.0 / 200.0, "1.790"),
    ("M2 ALU 旁路", 1.0, 32.0 / 200.0, 122.0 / 200.0, 4.0 / 200.0, "1.790"),
    ("M3 载入互锁", 1.0, 0.0, 122.0 / 200.0, 4.0 / 200.0, "1.630"),
    ("M4 两位预测", 1.0, 0.0, 16.0 / 200.0, 4.0 / 200.0, "1.100"),
  ))

  // 图例（顶部右侧）
  let ly = 7.10
  let leg = (
    (3.15, accent.lighten(72%), accent, "理想基础 1.0"),
    (5.85, amber.lighten(70%), amber, "数据停顿"),
    (8.05, warn.lighten(74%), warn, "分支冲刷"),
    (10.25, grey, ink, "流水排空"),
  )
  for (lx, fc, sc, txt) in leg {
    rect((lx, ly - 0.14), (lx + 0.36, ly + 0.14), fill: fc, stroke: 0.65pt + sc)
    content((lx + 0.48, ly), anchor: "west", tiny[#txt])
  }
})
