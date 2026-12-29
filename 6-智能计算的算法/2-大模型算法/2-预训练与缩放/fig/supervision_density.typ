#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左半区：双向掩码预训练
  content((4.15, 5.85), anchor: "center", text(fill: slt_s)[双向掩码编码（约 15% 遮盖位置回传损失）])

  let toks_b = ($x_1$, [掩码], $x_3$, $x_4$)
  for i in range(4) {
    let x0 = i * 2.15
    let is_m = (i == 1)
    card(draw, (x0, 4.10), (x0 + 1.85, 5.10), toks_b.at(i),
      bg: if is_m { org_f } else { slt_f },
      st: if is_m { org_s } else { slt_s })
  }
  line((0.92, 4.10), (2.75, 3.25), stroke: 0.8pt + slt_s, mark: arrow(slt_s))
  line((5.22, 4.10), (3.40, 3.25), stroke: 0.8pt + slt_s, mark: arrow(slt_s))
  line((7.37, 4.10), (3.65, 3.25), stroke: 0.8pt + slt_s, mark: arrow(slt_s))
  card(draw, (1.65, 2.25), (4.55, 3.25), [仅还原 $hat(x)_2$], bg: org_f, st: org_s)

  card(draw, (0.0, 0.20), (8.30, 1.80),
    [非遮盖词元不产生监督梯度\ 下游迁移需挂载专属任务输出头],
    bg: slt_f, st: slt_s)

  // 右半区：因果自回归预训练
  let dx = 9.40
  content((dx + 4.15, 5.85), anchor: "center", text(fill: blue_s)[因果自回归预测（100% 位置同步回传梯度）])

  let toks_g = ($x_1$, $x_2$, $x_3$, $x_4$)
  let preds_g = ($hat(x)_2$, $hat(x)_3$, $hat(x)_4$, $hat(x)_5$)
  for i in range(4) {
    let x0 = dx + i * 2.15
    card(draw, (x0, 4.10), (x0 + 1.85, 5.10), toks_g.at(i), bg: white, st: blue_s)
    line((x0 + 0.925, 4.10), (x0 + 0.925, 3.25), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
    card(draw, (x0, 2.25), (x0 + 1.85, 3.25), preds_g.at(i), bg: blue_f, st: blue_s)
  }
  for i in range(3) {
    let xa = dx + i * 2.15 + 1.85
    let xb = dx + (i + 1) * 2.15
    line((xa, 4.60), (xb, 4.60), stroke: 0.8pt + blue_s, mark: arrow(blue_s))
  }

  card(draw, (dx, 0.20), (dx + 8.30, 1.80),
    [全序列位置并行充当下一词元目标\ 下游任务直接统一为条件前缀续写],
    bg: grn_f, st: grn_s)
})
