#import "common.typ": *

#show: fig_page

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 左侧：6 节点候选词元树
  content((3.2, 6.55), text(size: 8.5pt, fill: ink)[多分支合并候选词元树（DFS 编号 0..5）])

  let nodes = (
    (3.2, 5.2, "0: 根"),
    (1.8, 3.8, "1: A1"),
    (0.9, 2.4, "2: A2"),
    (0.9, 1.0, "3: A3"),
    (2.9, 2.4, "4: B2"),
    (4.9, 3.8, "5: C1"),
  )
  let edges = ((0, 1), (1, 2), (2, 3), (1, 4), (0, 5))

  for e in edges {
    let u = nodes.at(e.at(0))
    let v = nodes.at(e.at(1))
    line((u.at(0), u.at(1) - 0.36), (v.at(0), v.at(1) + 0.36), stroke: 0.8pt + muted, mark: (end: ">", size: 0.12))
  }

  for idx in range(nodes.len()) {
    let nd = nodes.at(idx)
    let is_hi = idx == 0 or idx == 1 or idx == 4
    let fcol = if is_hi { accent_light } else { panel }
    let scol = if is_hi { accent } else { border }
    rect((nd.at(0) - 0.75, nd.at(1) - 0.35), (nd.at(0) + 0.75, nd.at(1) + 0.35), radius: 3pt, fill: fcol, stroke: 0.8pt + scol)
    content((nd.at(0), nd.at(1)), text(size: 8pt, fill: ink)[#nd.at(2)])
  }
  content((3.2, -0.35), text(size: 7.5pt, fill: accent)[高亮路径：节点 4 仅继承祖先 0 与 1])

  // 右侧：6x6 拓扑感知树形注意力掩码矩阵
  content((12.0, 6.55), text(size: 8.5pt, fill: ink)[树形因果注意力掩码（深色可见，空白屏蔽）])

  let mx = 9.3
  let my = 5.15
  let cs = 0.82
  let mask = (
    (1, 0, 0, 0, 0, 0),
    (1, 1, 0, 0, 0, 0),
    (1, 1, 1, 0, 0, 0),
    (1, 1, 1, 1, 0, 0),
    (1, 1, 0, 0, 1, 0),
    (1, 0, 0, 0, 0, 1),
  )

  for j in range(6) {
    content((mx + j * cs + cs / 2, my + 0.45), text(size: 7.5pt, fill: muted)[#j])
  }
  content((mx + 3 * cs, my + 0.85), text(size: 7.5pt, fill: muted)[被注视键值列 (Key)])

  for i in range(6) {
    let y0 = my - (i + 1) * cs
    content((mx - 0.35, y0 + cs / 2), text(size: 7.5pt, fill: if i == 4 { accent } else { muted })[#i])
    for j in range(6) {
      let x0 = mx + j * cs
      let vis = mask.at(i).at(j) == 1
      let cell_fill = if vis and i == 4 { accent } else if vis { accent_mid } else { panel }
      rect((x0, y0), (x0 + cs, y0 + cs), fill: cell_fill, stroke: 0.6pt + border)
      content(
        (x0 + cs / 2, y0 + cs / 2),
        text(size: 7.5pt, fill: if vis and i == 4 { white } else if vis { ink } else { border })[#if vis { "0" } else { "-∞" }],
      )
    }
  }
  content((mx + 3 * cs, -0.35), text(size: 7.5pt, fill: muted)[第 4 行屏蔽兄弟节点 2, 3, 5，单核并行无串味])
})
