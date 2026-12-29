// 9.2.2 布洛赫球面、贝尔纠缠线路与 Grover 相长相消振幅干涉示意图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左面板 单比特布洛赫球面与双比特贝尔纠缠
  rect((0.0, 0.0), (6.75, 5.70), radius: 0.12, fill: lightbg, stroke: 0.7pt + ink.lighten(45%))
  content((3.37, 5.38), anchor: "center", small[*单比特布洛赫球面与双比特贝尔纠缠制备*])

  // 布洛赫球面 (中心 1.85, 3.35, 半径 1.25)
  let cx = 1.85
  let cy = 3.35
  let r = 1.20
  circle((cx, cy), radius: r, fill: white, stroke: 0.85pt + ink)
  // 赤道椭圆
  arc((cx - r, cy), start: 180deg, stop: 360deg, radius: (r, 0.36), stroke: 0.7pt + accent)
  arc((cx + r, cy), start: 0deg, stop: 180deg, radius: (r, 0.36), stroke: (paint: accent.lighten(30%), thickness: 0.6pt, dash: "dashed"))
  // 坐标轴 Z, X, Y
  line((cx, cy), (cx, cy + 1.42), stroke: 0.75pt + ink, mark: arr(ink))
  line((cx, cy), (cx, cy - 1.38), stroke: (paint: ink.lighten(30%), thickness: 0.65pt, dash: "dashed"))
  line((cx, cy), (cx + 1.40, cy), stroke: 0.75pt + ink, mark: arr(ink))
  line((cx, cy), (cx - 0.82, cy - 0.45), stroke: 0.75pt + ink, mark: arr(ink))
  content((cx + 0.38, cy + 1.40), tiny[$|0 chevron.r$])
  content((cx + 0.38, cy - 1.38), tiny[$|1 chevron.r$])
  content((cx + 1.52, cy - 0.05), tiny[$Y$])
  content((cx - 0.96, cy - 0.50), tiny[$X$])
  // 状态矢量 |psi>
  let px = cx + 0.68
  let py = cy + 0.82
  line((cx, cy), (px, py), stroke: 1.25pt + warn, mark: arr(warn))
  line((px, py), (px, cy - 0.16), stroke: (paint: warn.lighten(25%), thickness: 0.6pt, dash: "dotted"))
  line((cx, cy), (px, cy - 0.16), stroke: 0.65pt + warn.lighten(25%))
  content((px + 0.28, py + 0.16), tiny(text(fill: warn)[$|psi chevron.r$]))
  content((cx + 0.20, cy + 0.52), tiny[$theta$])
  content((cx + 0.36, cy - 0.22), tiny[$phi$])

  // 右侧公式说明框
  unit(draw, (3.60, 2.50), (6.52, 4.88), bg: white, c: accent,
    [#tiny[相对相位决定干涉方向\
     $|psi chevron.r = cos(theta / 2)|0 chevron.r$\
     $+ e^(i phi) sin(theta / 2)|1 chevron.r$\
     #v(2pt)
     归一化 $|alpha|^2 + |beta|^2 = 1$\
     全局相位 $e^(i gamma)$ 不可观测]])

  // 下方 贝尔纠缠态线路
  rect((0.22, 0.22), (6.52, 1.88), radius: 0.08, fill: white, stroke: 0.65pt + purple)
  content((3.37, 1.63), tiny(text(fill: purple)[*贝尔最大纠缠态线路（不可分解为单比特张量积）*]))
  // q0, q1 wires
  content((0.68, 1.15), tiny[$q_0 = |0 chevron.r$])
  content((0.68, 0.58), tiny[$q_1 = |0 chevron.r$])
  line((1.30, 1.15), (4.15, 1.15), stroke: 0.8pt + ink)
  line((1.30, 0.58), (4.15, 0.58), stroke: 0.8pt + ink)
  // H gate on q0
  unit(draw, (1.68, 0.92), (2.22, 1.38), new: true, r: 0.05, tiny[*H*])
  // CNOT q0 -> q1
  circle((3.05, 1.15), radius: 0.09, fill: purple, stroke: none)
  line((3.05, 1.15), (3.05, 0.40), stroke: 0.9pt + purple)
  circle((3.05, 0.58), radius: 0.18, fill: none, stroke: 0.9pt + purple)
  line((2.87, 0.58), (3.23, 0.58), stroke: 0.9pt + purple)
  content((5.32, 0.86), tiny[$|Phi^+ chevron.r = frac(|00 chevron.r + |11 chevron.r, sqrt(2))$])

  // 右面板 振幅相长相消干涉（Grover N=16 示例）
  rect((7.05, 0.0), (14.0, 5.70), radius: 0.12, fill: lightbg, stroke: 0.7pt + ink.lighten(45%))
  content((10.52, 5.38), anchor: "center", small[*量子叠加与干涉放大（以 $N=16$ Grover 搜索为例）*])

  // 步骤 1 均匀叠加
  rect((7.28, 3.62), (13.76, 5.02), radius: 0.08, fill: white, stroke: 0.65pt + accent)
  content((9.15, 4.76), tiny[*① $H^(times.o 4)$ 均匀叠加*（各振幅 $1 / 4$）])
  line((7.55, 3.92), (11.15, 3.92), stroke: 0.6pt + ink)
  for i in range(8) {
    let bx = 7.72 + i * 0.41
    let col = if i == 5 { warn } else { accent.lighten(25%) }
    rect((bx, 3.92), (bx + 0.24, 4.40), fill: col, stroke: 0.4pt + ink)
  }
  content((12.48, 4.28), tiny[此时直接测量仅以\ $1 / 16 = 6.25%$ 概率\ 随机坍缩命中目标])

  // 步骤 2 相位预言机翻转目标符号
  rect((7.28, 1.92), (13.76, 3.36), radius: 0.08, fill: white, stroke: 0.65pt + purple)
  content((9.30, 3.10), tiny[*② 相位预言机 $O_f$ 翻转目标振幅符号*])
  line((7.55, 2.52), (11.15, 2.52), stroke: 0.6pt + ink)
  // 均值虚线
  line((7.55, 2.86), (11.15, 2.86), stroke: (paint: purple, thickness: 0.65pt, dash: "dashed"))
  for i in range(8) {
    let bx = 7.72 + i * 0.41
    if i == 5 {
      rect((bx, 2.06), (bx + 0.24, 2.52), fill: warn, stroke: 0.4pt + ink)
    } else {
      rect((bx, 2.52), (bx + 0.24, 2.96), fill: accent.lighten(25%), stroke: 0.4pt + ink)
    }
  }
  content((12.48, 2.62), tiny[目标振幅翻为 $-1 / 4$\ 全体均值 $overline(alpha)$ 拉低\ 准备关于均值反射])

  // 步骤 3 扩散反射实现相长与相消干涉
  rect((7.28, 0.22), (13.76, 1.66), radius: 0.08, fill: white, stroke: 0.65pt + ok)
  content((9.95, 1.40), tiny[*③ $O(sqrt(N))=3$ 轮扩散反射后相长与相消干涉*])
  line((7.55, 0.46), (11.15, 0.46), stroke: 0.6pt + ink)
  for i in range(8) {
    let bx = 7.72 + i * 0.41
    if i == 5 {
      rect((bx, 0.46), (bx + 0.24, 1.22), fill: ok, stroke: 0.5pt + ink)
    } else {
      rect((bx, 0.46), (bx + 0.24, 0.55), fill: grey, stroke: 0.4pt + ink.lighten(30%))
    }
  }
  content((12.48, 0.90), tiny[错误路径相消抵消\ 目标路径相长放大\ 命中率达 $96.13%$])
})
