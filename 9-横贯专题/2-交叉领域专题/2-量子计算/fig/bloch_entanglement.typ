// 单比特布洛赫球面相对相位与双比特贝尔纠缠态及不可克隆约束
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：布洛赫球面
  rect((0, 0), (8.2, 7.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((4.1, 7.08), anchor: "center", text(fill: blue)[单量子比特布洛赫球面与相对相位])

  // 球体与赤道椭圆
  circle((4.1, 4.15), radius: 1.85, fill: white, stroke: 0.9pt + slate)
  arc((2.25, 4.15), start: 180deg, stop: 360deg, radius: (1.85, 0.52), stroke: 0.75pt + slate)
  arc((2.25, 4.15), start: 180deg, stop: 0deg, radius: (1.85, 0.52), stroke: (paint: border, thickness: 0.7pt, dash: "dashed"))

  // 坐标轴
  line((4.1, 2.3), (4.1, 6.0), stroke: (paint: border, thickness: 0.7pt, dash: "dashed"))
  line((2.25, 4.15), (5.95, 4.15), stroke: (paint: border, thickness: 0.7pt, dash: "dashed"))

  // 极点与赤道基态标签（置于球外，避免框检冲突）
  content((4.1, 6.35), anchor: "center", small($|0 chevron.r$))
  content((4.1, 1.92), anchor: "center", small($|1 chevron.r$))
  content((6.55, 4.15), anchor: "center", small($|+ chevron.r$))
  content((1.65, 4.15), anchor: "center", small($|- chevron.r$))

  // 状态向量与投影
  line((4.1, 4.15), (5.15, 5.25), stroke: 1.2pt + blue, mark: arrow(blue))
  line((5.15, 5.25), (5.15, 3.85), stroke: (paint: orange, thickness: 0.7pt, dash: "dotted"))
  line((4.1, 4.15), (5.15, 3.85), stroke: 0.8pt + orange)
  content((4.42, 4.95), anchor: "center", tiny(text(fill: blue)[$theta$]))
  content((4.72, 3.72), anchor: "center", tiny(text(fill: orange)[$phi$]))
  content((5.58, 5.45), anchor: "center", small(text(fill: blue)[$|psi chevron.r$]))

  // 底部公式盒
  boxnode(draw, (0.35, 0.3), (7.85, 1.45),
    small(text(fill: ink)[$|psi chevron.r = cos(theta/2)|0 chevron.r + e^(i phi) sin(theta/2)|1 chevron.r$\ 相对相位 $e^(i phi)$ 决定干涉正负方向]),
    bg: blue_bg, c: blue)

  // 右面板：贝尔纠缠线路与不可克隆
  rect((8.7, 0), (17.6, 7.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((13.15, 7.08), anchor: "center", text(fill: accent)[贝尔最大纠缠态与不可克隆约束])

  // 双比特量子线路
  content((9.2, 5.75), anchor: "center", small($|0 chevron.r$))
  content((9.2, 4.35), anchor: "center", small($|0 chevron.r$))
  line((9.55, 5.75), (13.35, 5.75), stroke: 0.85pt + ink)
  line((9.55, 4.35), (13.35, 4.35), stroke: 0.85pt + ink)

  // H 门
  boxnode(draw, (10.05, 5.32), (11.0, 6.18), small(text(fill: blue)[H]), bg: blue_bg, c: blue)

  // CNOT 门
  circle((12.15, 5.75), radius: 0.11, fill: accent, stroke: accent)
  line((12.15, 5.75), (12.15, 4.02), stroke: 0.9pt + accent)
  circle((12.15, 4.35), radius: 0.33, fill: white, stroke: 0.9pt + accent)
  line((11.82, 4.35), (12.48, 4.35), stroke: 0.85pt + accent)
  line((12.15, 4.02), (12.15, 4.68), stroke: 0.85pt + accent)

  // 贝尔输出态盒
  boxnode(draw, (13.35, 3.85), (17.35, 6.25),
    small(text(fill: green)[$|Phi^+ chevron.r = (|00 chevron.r + |11 chevron.r) / sqrt(2)$\ 行列式非零，不可分解\ 测量瞬间关联坍缩]),
    bg: green_bg, c: green)

  // 下方两条核心结论框
  boxnode(draw, (9.1, 2.0), (17.25, 3.35),
    small(text(fill: orange)[张量积扩维：$n$ 比特张成 $2^n$ 维复空间\ 50 比特需 16 PiB，60 比特达 16 EiB 模拟墙]),
    bg: orange_bg, c: orange)

  boxnode(draw, (9.1, 0.3), (17.25, 1.65),
    small(text(fill: redc)[不可克隆定理：酉算子线性性禁止复制未知叠加态\ 无法像经典导线扇出备份，改写编译与纠错]),
    bg: red_bg, c: redc)
})
