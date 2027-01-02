// 图1：故障-错误-失效三层因果传播链与硬件生命周期浴盆曲线
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：三层因果传播链与两道截断防线
  rect((0, 4.9), (17.8, 8.6), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.9, 8.15), anchor: "center", text(fill: accent)[故障-错误-失效三层因果链与容错截断防线])

  boxnode(draw, (0.4, 5.5), (4.5, 7.5),
    small(text(fill: orange)[故障（Fault）\ 粒子击穿 / 潜在缺陷]),
    bg: orange_bg, c: orange)
  line((4.5, 6.5), (6.5, 6.5), stroke: 0.9pt + orange, mark: arrow(orange))
  content((5.5, 6.95), anchor: "center", tiny(text(fill: orange)[路径激活]))

  boxnode(draw, (6.5, 5.5), (10.8, 7.5),
    small(text(fill: blue)[错误（Error）\ 内部比特状态偏离]),
    bg: blue_bg, c: blue)
  line((10.8, 6.5), (13.2, 6.5), stroke: 0.9pt + redc, mark: arrow(redc))
  content((12.0, 6.95), anchor: "center", tiny(text(fill: redc)[越过服务边界]))

  boxnode(draw, (13.2, 5.5), (17.4, 7.5),
    small(text(fill: redc)[失效（Failure）\ 对外违背服务规约]),
    bg: red_bg, c: redc)

  // 截断标注（放在箱体下沿外侧留白）
  content((8.65, 5.15), anchor: "center", tiny(text(fill: green)[防线一：ECC / 表决就地掩蔽错误]))
  content((15.3, 5.15), anchor: "center", tiny(text(fill: accent)[防线二：心跳侦测与秒级接管]))

  // 下半部：浴盆曲线
  rect((0, 0.0), (17.8, 4.4), radius: 0.14, fill: white, stroke: 0.75pt + border)
  content((8.9, 4.0), anchor: "center", text(fill: accent)[硬件生命周期瞬时失效率 $lambda(t)$ 浴盆曲线])

  // 坐标轴
  line((1.4, 0.8), (16.8, 0.8), stroke: 0.8pt + slate, mark: arrow(slate))
  line((1.4, 0.8), (1.4, 3.65), stroke: 0.8pt + slate, mark: arrow(slate))
  content((16.5, 0.45), anchor: "center", tiny[服役时间 $t$])
  content((0.75, 2.25), anchor: "center", tiny[$lambda(t)$])

  // 区域分割虚线
  line((5.0, 0.8), (5.0, 3.5), stroke: (paint: border, thickness: 0.7pt, dash: "dashed"))
  line((12.8, 0.8), (12.8, 3.5), stroke: (paint: border, thickness: 0.7pt, dash: "dashed"))

  // 浴盆曲线折线平滑拟合
  bezier((1.65, 3.35), (5.0, 1.55), (2.4, 1.85), (3.6, 1.58), stroke: 1.4pt + orange)
  line((5.0, 1.55), (12.8, 1.55), stroke: 1.4pt + green)
  bezier((12.8, 1.55), (16.2, 3.35), (14.4, 1.58), (15.5, 2.05), stroke: 1.4pt + redc)

  // 三阶段标签
  content((3.2, 3.05), anchor: "center", small(text(fill: orange)[早期夭折期]))
  content((3.2, 2.55), anchor: "center", tiny(text(fill: slate)[老化筛选剔除]))

  content((8.9, 2.65), anchor: "center", small(text(fill: green)[偶然随机期：$lambda(t) approx lambda$]))
  content((8.9, 2.08), anchor: "center", tiny(text(fill: slate)[$R(t) = e^(-lambda t)$，MTTF $= 1\/lambda$]))

  content((14.6, 3.05), anchor: "center", small(text(fill: redc)[晚期磨损期]))
  content((14.6, 2.55), anchor: "center", tiny(text(fill: slate)[电迁移与老化退役]))
})
