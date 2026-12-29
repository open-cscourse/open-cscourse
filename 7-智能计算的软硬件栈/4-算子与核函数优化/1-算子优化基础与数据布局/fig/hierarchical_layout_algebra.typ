// 7.4.1 层次化形状步长布局代数将 4x8 矩阵重组为 2x4 子块视图
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：4x8 物理偏移矩阵按 2x4 子块划分
  rect((0, 0.15), (8.45, 6.45), radius: 0.16, fill: bg_grey, stroke: 0.85pt + c_grey)
  content((4.22, 6.00), anchor: "center",
    small[$4 times 8$ 行主序矩阵切分为 $2 times 2$ 个 $2 times 4$ 子块])

  let mx = 0.76
  let my = 4.45
  let cw = 0.88
  let ch = 0.78
  let tones = ("blue", "orange", "green", "grey")
  let bcols = (c_blue, c_orange, c_green, c_grey)

  content((mx + 2 * cw, 5.42), anchor: "center", tiny(text(fill: c_blue)[块列 $c_t = 0$]))
  content((mx + 6 * cw, 5.42), anchor: "center", tiny(text(fill: c_orange)[块列 $c_t = 1$]))
  content((0.38, my - 0.15), anchor: "center", tiny[$r_t$\ $=0$])
  content((0.38, my - 2 * ch - 0.15), anchor: "center", tiny[$r_t$\ $=1$])

  for rt in range(2) {
    for ct in range(2) {
      let tid = rt * 2 + ct
      let bx0 = mx + ct * 4 * cw - 0.04
      let by1 = my - rt * 2 * ch + ch - 0.04
      let bx1 = mx + (ct + 1) * 4 * cw - 0.06
      let by0 = my - (rt + 1) * 2 * ch + ch + 0.04
      rect((bx0, by0), (bx1, by1), radius: 0.08, fill: none, stroke: 1.15pt + bcols.at(tid))
      for ri in range(2) {
        for ci in range(4) {
          let r = rt * 2 + ri
          let c = ct * 4 + ci
          let addr = rt * 16 + ct * 4 + ri * 8 + ci
          let x0 = mx + c * cw
          let y0 = my - r * ch
          let hit = (rt == 1 and ct == 1 and ri == 0 and ci == 2)
          box_node(draw, (x0, y0), (x0 + cw - 0.10, y0 + ch - 0.10),
            small[#addr], tone: if hit { "green" } else { tones.at(tid) },
            w: if hit { 1.3pt } else { 0.75pt })
        }
      }
    }
  }
  content((4.22, 0.85), anchor: "center",
    align(center, tiny[绿框位于块间 $(r_t=1, c_t=1)$ 与块内 $(r_i=0, c_i=2)$\ 对应一维线性物理偏移 22]))

  // 右侧：布局代数元组与推导框
  box_node(draw, (8.85, 4.65), (17.25, 6.45),
    [层次化形状步长元组 $L_"tiled" = (S, D)$\
     #small[$S = ((2, 2), (2, 4)), quad D = ((16, 4), (8, 1))$]],
    tone: "blue")

  line((13.05, 4.65), (13.05, 4.15), stroke: 0.9pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (8.85, 2.55), (17.25, 4.15),
    [同构坐标叶子内积求值\
     #small[$L_"tiled"(((1, 1), (0, 2))) = 1 times 16 + 1 times 4 + 0 times 8 + 2 times 1 = 22$]],
    tone: "green")

  box_node(draw, (8.85, 0.15), (17.25, 2.15),
    [连续化简与分布式复制扩展\
     #small[最内维步长 $1$ 推导宽度 $4$ 向量加载\ 设备轴取步长 $0$ 表达多卡广播复制]],
    tone: "orange")
})
