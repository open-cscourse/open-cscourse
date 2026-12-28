// 多文档序列打包块对角因果注意力隔离掩码与 WSD 学习率分支退火调度对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 多文档序列打包与块对角因果掩码
  rect((0, 0.55), (6.80, 5.85), radius: 0.12, stroke: 0.85pt + ink, fill: white)
  content((3.40, 5.50), anchor: "center", small[*多文档拼接序列打包与块对角因果掩码*])

  let labels = ("d0", "d0", "eos", "d1", "d1", "d1", "eos")
  let pos_lb = ("0", "1", "2", "0", "1", "2", "3")
  let cell = 0.49
  let gx = 2.85
  let gy = 4.62

  content((1.75, gy + 0.24), anchor: "center", tiny[词元归属])
  content((1.75, gy - 0.18), anchor: "center", tiny[文档内位置])
  for j in range(7) {
    let xc = gx + j * cell + cell / 2
    let col_doc = if j < 3 { accent } else { ok_col }
    content((xc, gy + 0.24), anchor: "center", tiny(text(fill: col_doc)[*#labels.at(j)*]))
    content((xc, gy - 0.18), anchor: "center", tiny[#pos_lb.at(j)])
  }

  let my_top = 4.24
  for i in range(7) {
    let y1 = my_top - i * cell
    let y0 = y1 - cell
    let rcol = if i < 3 { accent } else { ok_col }
    content((gx - 0.36, (y0 + y1) / 2), anchor: "center", tiny(text(fill: rcol)[#labels.at(i)]))
    for j in range(7) {
      let x0 = gx + j * cell
      let x1 = x0 + cell
      let same_doc = (i < 3 and j < 3) or (i >= 3 and j >= 3)
      let causal_allow = same_doc and (j <= i)
      let cross_doc_past = (not same_doc) and (j <= i)
      let bg_c = if causal_allow {
        if i < 3 { accent.lighten(78%) } else { ok_col.lighten(78%) }
      } else if cross_doc_past {
        warn.lighten(88%)
      } else {
        grey.lighten(50%)
      }
      rect((x0, y0), (x1, y1), fill: bg_c, stroke: 0.5pt + ink.lighten(35%))
      let sym = if causal_allow { "1" } else if cross_doc_past { "×" } else { "0" }
      let scol = if causal_allow { ink } else if cross_doc_past { warn } else { ink.lighten(55%) }
      content(((x0 + x1) / 2, (y0 + y1) / 2), anchor: "center", tiny(text(fill: scol)[#sym]))
    }
  }
  unit(draw, (0.22, 1.35), (2.08, 3.25),
    tiny[*掩码图例*\ `1` 同文档可见\ `×` 跨文档屏蔽\ `0` 未来词屏蔽\ 边界位置归零],
    bg: grey.lighten(60%), c: ink.lighten(35%), w: 0.65pt)

  // 右栏 WSD 预热—稳定—快速衰减调度器对比余弦退火
  let dx = 7.12
  rect((dx, 0.55), (W, 5.85), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(97%))
  content((dx + 3.54, 5.50), anchor: "center", small(text(fill: accent)[*WSD 学习率调度与随时分支退火续训*]))

  let ox = dx + 1.02
  let oy = 2.48
  line((ox, oy), (W - 0.35, oy), stroke: 0.8pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 5.02), stroke: 0.8pt + ink, mark: arrow(ink))
  content(((ox + W - 0.35) / 2, 2.15), anchor: "center", tiny[累计训练词元步数 $t$])
  content((ox - 0.12, 4.72), anchor: "east", tiny[学习率\ $eta(t)$])

  line((ox, oy), (ox + 0.52, 4.62), stroke: 0.9pt + ink.lighten(45%))
  bezier((ox + 0.52, 4.62), (ox + 3.25, 2.58), (ox + 1.75, 4.62), (ox + 2.25, 2.58),
    stroke: (paint: ink.lighten(35%), thickness: 0.95pt, dash: "dashed"))
  content((ox + 1.78, 3.42), anchor: "center", tiny(text(fill: ink.lighten(25%))[固定余弦退火]))

  line((ox, oy), (ox + 0.52, 4.62), stroke: 1.25pt + accent)
  line((ox + 0.52, 4.62), (ox + 4.35, 4.62), stroke: 1.25pt + accent)
  content((ox + 2.52, 4.86), anchor: "center", tiny(text(fill: accent)[*恒定学习率稳定期（无需预设总步数）*]))

  circle((ox + 2.68, 4.62), radius: 0.07, fill: warn, stroke: none)
  line((ox + 2.68, 4.62), (ox + 3.35, 2.58), stroke: 1.15pt + warn)
  content((ox + 3.38, 2.78), anchor: "west", tiny(text(fill: warn)[分支1退火]))

  circle((ox + 4.35, 4.62), radius: 0.07, fill: ok_col, stroke: none)
  line((ox + 4.35, 4.62), (ox + 5.02, 2.58), stroke: 1.15pt + ok_col)
  content((ox + 4.82, 3.85), anchor: "west", tiny(text(fill: ok_col)[续训\ 退火]))

  unit(draw, (dx + 0.28, 0.76), (W - 0.28, 1.92),
    tiny[*退火期高质量数据与长上下文协同*\ 末尾 $10%$ 至 $20%$ 衰减段同步切入精选高质退火语料，\ 并分阶段扩展序列窗口以低成本完成冲刺与中途评估],
    bg: white, c: accent, w: 0.75pt)

  content((W / 2, 0.18), anchor: "center",
    small[块对角掩码在零填充浪费下阻断跨文档干扰，WSD 调度解除了余弦退火须预先锁死总词元数的限制])
})
