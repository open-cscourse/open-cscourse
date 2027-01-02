// 符号执行与混合执行（KLEE / SAGE）路径约束翻转与灰盒协同
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.75), anchor: "center", text(fill: ink)[混合符号执行（KLEE / SAGE）路径约束翻转与灰盒协同])

  // 上排流程
  boxnode(draw, (0.4, 4.75), (4.4, 7.0),
    small(text(fill: blue)[具体种子输入\ 真实环境全速运行]),
    bg: blue_bg, c: blue)
  line((4.4, 5.88), (5.2, 5.88), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (5.2, 4.75), (10.8, 7.0),
    small(text(fill: orange)[旁路收集符号轨迹\ 符号存储 $y = 2 alpha_0 + 5$\ 路径约束 $Phi = c_1 and dots and c_k$]),
    bg: orange_bg, c: orange)
  line((10.8, 5.88), (11.6, 5.88), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (11.6, 4.75), (17.2, 7.0),
    small(text(fill: redc)[单点翻转目标分支\ $Phi_"flip" = c_1 and dots and not c_k$\ 构造未达分支约束]),
    bg: red_bg, c: redc)

  // 右下 SMT 求解
  line((14.4, 4.75), (14.4, 3.35), stroke: 0.85pt + redc, mark: arrow(redc))

  boxnode(draw, (10.6, 0.55), (17.2, 3.35),
    small(text(fill: green)[SMT 求解器一步算穿窄门\ 生成破关新种子\ 回注灰盒语料库]),
    bg: green_bg, c: green)

  // 回注箭头至左上
  line((10.6, 2.7), (9.8, 2.7), (9.8, 4.0), (2.4, 4.0), (2.4, 4.75), stroke: 0.85pt + green, mark: arrow(green))
  content((6.1, 4.28), anchor: "center", tiny(text(fill: green)[新种子驱动下一轮执行]))

  // 左下边界说明
  boxnode(draw, (0.4, 0.55), (9.2, 3.35),
    small(text(fill: ink)[协同分工与数理瓶颈\ 灰盒高速铺广度，停滞时唤醒符号求解\ 瓶颈：$2^d$ 路径爆炸与哈希不可逆]),
    bg: white, c: slate)
})
