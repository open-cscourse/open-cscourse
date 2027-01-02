// 图 3：载入使用（Load-Use）1 周期互锁气泡与 MEM/WB 旁路时序图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  let cw = 1.42
  let x0 = 3.10
  let ch = 0.74

  // 时钟周期表头
  content((1.50, 4.15), anchor: "center", small[*指令序列*])
  for i in range(7) {
    let cx = x0 + i * cw + cw / 2
    content((cx, 4.15), anchor: "center", small[*T#(i + 1)*])
    line((x0 + i * cw, 0.95), (x0 + i * cw, 3.85), stroke: 0.45pt + grey.darken(15%))
  }
  line((x0 + 7 * cw, 0.95), (x0 + 7 * cw, 3.85), stroke: 0.45pt + grey.darken(15%))

  // 指令标签
  content((1.50, 3.30), anchor: "center", raw("LW  x4, 0(x1)"))
  content((1.50, 2.32), anchor: "center", text(fill: warn)[*插入气泡 (NOP)*])
  content((1.50, 1.34), anchor: "center", raw("ADD x3, x3, x4"))

  let cell(col, row_y, label, fill_c, stroke_c, tc: ink) = {
    let ax = x0 + col * cw + 0.08
    let bx = x0 + (col + 1) * cw - 0.08
    rect((ax, row_y - ch / 2), (bx, row_y + ch / 2), radius: 0.08, fill: fill_c, stroke: 0.8pt + stroke_c)
    content(((ax + bx) / 2, row_y), anchor: "center", tiny(text(fill: tc)[*#label*]))
  }

  // Row 1: LW x4, 0(x1) -> T1..T5
  let lw_stages = ("IF", "ID", "EX", "MEM", "WB")
  for (idx, st) in lw_stages.enumerate() {
    let fc = if st == "MEM" { accent.lighten(82%) } else { white }
    let sc = if st == "MEM" { accent } else { ink }
    cell(idx, 3.30, st, fc, sc)
  }

  // Row 2: Interlock bubble injected at T4 into ID/EX -> EX(T4), MEM(T5), WB(T6)
  cell(3, 2.32, "气泡", warn.lighten(86%), warn, tc: warn)

  // Row 3: ADD x3, x3, x4 -> IF(T2), ID(T3), ID冻结(T4), EX(T5), MEM(T6), WB(T7)
  cell(1, 1.34, "IF", white, ink)
  cell(2, 1.34, "ID", white, ink)
  cell(3, 1.34, "ID 冻结", warn.lighten(90%), warn, tc: warn)
  cell(4, 1.34, "EX 旁路", accent.lighten(82%), accent, tc: accent)
  cell(5, 1.34, "MEM", white, ink)
  cell(6, 1.34, "WB", white, ink)

  // 关键旁路箭头：LW MEM 末（T4 右侧）-> ADD EX 入口（T5 左侧）
  let p_src = (x0 + 4 * cw - 0.08, 2.93)
  let p_dst = (x0 + 4 * cw + 0.08, 1.71)
  line(p_src, (x0 + 4 * cw, 2.93), (x0 + 4 * cw, 1.71), p_dst,
    stroke: 1.15pt + accent, mark: arrow(accent))

  // 顶部与底部注释
  content((x0 + 3.5 * cw, 0.42), anchor: "center",
    small[T3 检测到 `EX.mem_read` 命中 `ID.rs2`：T4 冻结 PC 与 IF/ID 并向 EX 注入 1 个气泡，T5 经 MEM/WB 旁路送达数据])
})
