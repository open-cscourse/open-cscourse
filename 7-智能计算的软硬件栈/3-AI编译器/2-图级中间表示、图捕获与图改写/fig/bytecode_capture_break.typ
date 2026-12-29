// 字节码级符号抽象求值、图断裂分段续接与运行期守卫快速路径。
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 上层运行期快速复用路径
  box-node(draw, (0.0, 4.1), (3.4, 5.5),
    [Python 函数帧\ PEP 523 钩子拦截],
    fill-c: slate-f, stroke-c: slate-s)

  line((3.4, 4.8), (4.4, 4.8), stroke: 0.9pt + slate-s, mark: arrow(slate-s))

  box-node(draw, (4.4, 4.1), (8.6, 5.5),
    [C++ 运行期守卫核验\ 设备、精度、步长与分支],
    fill-c: blue-f, stroke-c: blue-s)

  line((8.6, 4.8), (10.6, 4.8), stroke: 0.95pt + green-s, mark: arrow(green-s))
  content((9.6, 5.18), anchor: "center", text(size: 7.6pt, fill: green-s)[守卫命中])

  box-node(draw, (10.6, 4.1), (16.8, 5.5),
    [跳过解释器与前端，直调缓存核函数],
    fill-c: green-f, stroke-c: green-s)

  // 守卫未命中进入字节码捕获与图断裂分段
  line((6.5, 4.1), (6.5, 3.0), (2.0, 3.0), (2.0, 2.2), stroke: 0.9pt + orange-s, mark: arrow(orange-s))
  content((4.3, 3.35), anchor: "center", text(size: 7.6pt, fill: orange-s)[首次调用或守卫失配])

  box-node(draw, (0.0, 0.5), (4.0, 2.2),
    [字节码符号求值\ 追踪前缀子图 G1],
    fill-c: blue-f, stroke-c: blue-s)

  line((4.0, 1.35), (4.8, 1.35), stroke: 0.9pt + orange-s, mark: arrow(orange-s))

  box-node(draw, (4.8, 0.5), (9.0, 2.2),
    [触发图断裂\ 先执行 G1 算实张量],
    fill-c: orange-f, stroke-c: orange-s)

  line((9.0, 1.35), (9.8, 1.35), stroke: 0.9pt + orange-s, mark: arrow(orange-s))

  box-node(draw, (9.8, 0.5), (13.3, 2.2),
    [回退解释器\ 执行外部扩展],
    fill-c: slate-f, stroke-c: slate-s)

  line((13.3, 1.35), (14.1, 1.35), stroke: 0.9pt + blue-s, mark: arrow(blue-s))

  box-node(draw, (14.1, 0.5), (17.5, 2.2),
    [续接函数恢复\ 编译后继图 G2],
    fill-c: green-f, stroke-c: green-s)
})
