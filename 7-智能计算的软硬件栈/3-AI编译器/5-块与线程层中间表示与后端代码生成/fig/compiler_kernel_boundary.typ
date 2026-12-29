// 7.3.5 通用图编译器自动化底座与专用精调核函数原语的协同边界
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左区：通用图编译器自动融合（7.3）
  card(draw, (0.0, 1.95), (8.1, 5.25),
    [通用图编译器自动融合区（7.3）\ #v(3pt)
     #small[门控激活长链与旋转位置编码]\
     #small[常规行归约、层归一化与交叉熵]\
     #small[前反向最小割重算与显存复用]],
    tone: "green")

  // 右区：专用精调核函数定制（7.4）
  card(draw, (9.1, 1.95), (17.2, 5.25),
    [专用精调核函数定制区（7.4）\ #v(3pt)
     #small[分块注意力在线重排与线程束分工]\
     #small[低比特量化位解包与矩阵指令交织]\
     #small[分页键值缓存寻址与混合专家路由]],
    tone: "orange")

  // 底部协同底座
  line((4.05, 1.95), (4.05, 1.35), stroke: 0.85pt + c_green, mark: arrow(c_green))
  line((13.15, 1.95), (13.15, 1.35), stroke: 0.85pt + c_orange, mark: arrow(c_orange))

  card(draw, (0.0, 0.0), (17.2, 1.35),
    [精调核函数注册为自定义原语，通用图编译器在外围自动融合常规子图],
    tone: "blue")
})
