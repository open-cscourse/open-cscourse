// 7.1 全节统一视觉色板与基础图形原语。
// 角色固定色系：深青=计算单元，暖橙=控制与调度，浅蓝=片上存储，墨绿=异步搬运引擎，深灰=片外存储与互连。
#import "@preview/cetz:0.5.3": canvas, draw
#let c_comp  = rgb("#0B7285")
#let c_ctrl  = rgb("#D9480F")
#let c_mem   = rgb("#1971C2")
#let c_dma   = rgb("#2B8A3E")
#let c_inter = rgb("#495057")
#let ink     = rgb("#1F2D3A")
#let grey    = luma(240)
#let base(body) = {
  set page(width: auto, height: auto, margin: 6pt, fill: white)
  set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
  body
}
#let arrow(c) = (end: ">", fill: c, scale: 0.55)
#let small(body) = text(size: 6.5pt, body)
#let tiny(body) = text(size: 5.8pt, body)
#let box_role(draw, a, b, body, role: c_comp, w: 0.9pt, dashed: false) = {
  import draw: *
  let st = if dashed { (paint: role, thickness: w, dash: "dashed") } else { w + role }
  rect(a, b, radius: 0.1, stroke: st, fill: role.lighten(88%))
  content((a, 50%, b), align(center, body))
}
