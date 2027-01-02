// 端到端形式化验证系统精化证明链、四大里程碑与工程边界
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.75), anchor: "center", text(fill: ink)[端到端形式化验证精化链与四大里程碑])

  // 顶部精化链
  boxnode(draw, (0.4, 5.35), (3.9, 7.05),
    small(text(fill: blue)[抽象规约\ 状态机与定理]),
    bg: blue_bg, c: blue)
  line((3.9, 6.2), (4.8, 6.2), stroke: 0.85pt + blue, mark: arrow(blue))
  content((4.35, 6.52), anchor: "center", tiny(text(fill: blue)[精化]))

  boxnode(draw, (4.8, 5.35), (8.4, 7.05),
    small(text(fill: blue)[设计规约\ Haskell 模型]),
    bg: blue_bg, c: blue)
  line((8.4, 6.2), (9.3, 6.2), stroke: 0.85pt + orange, mark: arrow(orange))
  content((8.85, 6.52), anchor: "center", tiny(text(fill: orange)[精化]))

  boxnode(draw, (9.3, 5.35), (12.9, 7.05),
    small(text(fill: orange)[C 实现源码\ 万行级 TCB]),
    bg: orange_bg, c: orange)
  line((12.9, 6.2), (13.8, 6.2), stroke: 0.85pt + green, mark: arrow(green))
  content((13.35, 6.52), anchor: "center", tiny(text(fill: green)[等价]))

  boxnode(draw, (13.8, 5.35), (17.2, 7.05),
    small(text(fill: green)[目标机器码\ 翻译验证/编译]),
    bg: green_bg, c: green)

  // 中部四大里程碑
  boxnode(draw, (0.4, 2.35), (4.35, 4.75),
    small(text(fill: blue)[seL4 微内核\ 1 万行 C · 20 万行证明\ 内存与隔离安全]),
    bg: white, c: blue)

  boxnode(draw, (4.7, 2.35), (8.65, 4.75),
    small(text(fill: green)[CompCert 编译器\ Coq 语义保持\ 零错误编译]),
    bg: white, c: green)

  boxnode(draw, (9.0, 2.35), (12.95, 4.75),
    small(text(fill: orange)[FSCQ 文件系统\ 崩溃霍尔逻辑\ 抗断电与乱序写]),
    bg: white, c: orange)

  boxnode(draw, (13.3, 2.35), (17.2, 4.75),
    small(text(fill: ink)[IronFleet / EverCrypt\ TLA+ 分布式共识\ F\* 常数时间密码]),
    bg: white, c: slate)

  // 底部成本与边界横幅
  boxnode(draw, (0.4, 0.4), (17.2, 1.85),
    small(text(fill: redc)[成本与边界：证明膨胀 5 至 20 倍，聚焦最小 TCB；\ 启动汇编、MMU/DMA 与物理故障属外部公理]),
    bg: red_bg, c: redc)
})
