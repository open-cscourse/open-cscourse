#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let labels = ("d0", "d0", "eos", "d1", "d1", "d1", "eos")
  let pos_lb = ("0", "1", "2", "0", "1", "2", "3")
  let cell = 0.76
  let gx = 2.05
  let my_top = 5.45

  content((1.00, 6.22), anchor: "center", sm[词元归属])
  content((1.00, 5.78), anchor: "center", sm[文档位置])
  for j in range(7) {
    let xc = gx + j * cell + cell / 2
    let c_doc = if j < 3 { blue_s } else { grn_s }
    content((xc, 6.22), anchor: "center", sm(text(fill: c_doc)[#labels.at(j)]))
    content((xc, 5.78), anchor: "center", sm[#pos_lb.at(j)])
  }

  for i in range(7) {
    let y1 = my_top - i * cell
    let y0 = y1 - cell
    let rcol = if i < 3 { blue_s } else { grn_s }
    content((gx - 0.50, (y0 + y1) / 2), anchor: "center", sm(text(fill: rcol)[#labels.at(i)]))
    for j in range(7) {
      let x0 = gx + j * cell
      let x1 = x0 + cell
      let same_doc = (i < 3 and j < 3) or (i >= 3 and j >= 3)
      let allow = same_doc and (j <= i)
      let cross_past = (not same_doc) and (j <= i)
      let bg_c = if allow {
        if i < 3 { blue_f } else { grn_f }
      } else if cross_past { org_f } else { slt_f }
      let st_c = if allow {
        if i < 3 { blue_s } else { grn_s }
      } else if cross_past { org_s } else { slt_s.lighten(40%) }
      rect((x0, y0), (x1, y1), fill: bg_c, stroke: 0.65pt + st_c)
      let sym = if allow { "1" } else if cross_past { "×" } else { "0" }
      let scol = if allow { ink } else if cross_past { org_s } else { slt_s }
      content(((x0 + x1) / 2, (y0 + y1) / 2), anchor: "center", sm(text(fill: scol)[#sym]))
    }
  }

  // 右侧三张机制说明卡片
  card(draw, (8.20, 4.45), (17.70, 5.95),
    [无填充拼接消除无效算力\ 变长文档追加结束符拼接，占空比达 100%],
    bg: blue_f, st: blue_s)

  card(draw, (8.20, 2.35), (17.70, 3.85),
    [文档边界相对位置归零\ 新文档首词位置重置为 0，消除旋转位置偏移],
    bg: grn_f, st: grn_s)

  card(draw, (8.20, 0.25), (17.70, 1.75),
    [块对角掩码阻断跨文档污染\ 左下 × 区屏蔽前序文档，仅同文档历史可见],
    bg: org_f, st: org_s)
})
