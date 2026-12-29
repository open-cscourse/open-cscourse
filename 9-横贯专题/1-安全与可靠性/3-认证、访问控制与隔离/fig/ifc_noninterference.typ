// 9.1.3 语言级信息流控制、分支程序计数器标签与无干扰性边界。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧两类潜在泄密通道
  boxnode(draw, (0.0, 3.8), (5.3, 6.2),
    [显式赋值信息流 \ #small[`pub = secret` \ 右值高密级流向公开变量]],
    bg: orange_f, c: orange_s)

  boxnode(draw, (0.0, 0.6), (5.3, 3.0),
    [条件分支隐式信息流 \ #small[`if (secret) pub = 1` \ 高密分支抬升 `pc_label`]],
    bg: orange_f, c: orange_s)

  // 中部静态安全类型检查器
  boxnode(draw, (6.0, 2.0), (11.6, 4.8),
    [静态安全类型检查 \ #v(3pt) #small[校验联合不等式 \ `max(pc_label, rhs) <= dst`]],
    bg: blue_f, c: blue_s)

  line((5.3, 4.8), (6.0, 3.8), stroke: 0.85pt + orange_s, mark: arrow(orange_s))
  line((5.3, 2.0), (6.0, 3.0), stroke: 0.85pt + orange_s, mark: arrow(orange_s))

  // 右侧无干扰性保证与硬件侧信道边界
  boxnode(draw, (12.3, 3.8), (17.5, 6.2),
    [满足无干扰性准则 \ #small[高密输入任意变化 \ 低密正常输出恒定不变]],
    bg: green_f, c: green_s)

  boxnode(draw, (12.3, 0.6), (17.5, 3.0),
    [纯软件信息流边界 \ #small[耗时与缓存隐蔽信道 \ 需微结构防护配合]],
    bg: grey_f, c: grey_s)

  line((11.6, 3.8), (12.3, 4.8), stroke: 0.9pt + green_s, mark: arrow(green_s))
  line((11.6, 3.0), (12.3, 2.0), stroke: (paint: grey_s, thickness: 0.85pt, dash: "dashed"), mark: arrow(grey_s))
})
