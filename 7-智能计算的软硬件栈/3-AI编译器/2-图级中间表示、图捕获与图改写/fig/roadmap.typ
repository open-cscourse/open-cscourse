// 7.3.2 图级中间表示、图捕获与图改写开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.10
  let gap = 0.56
  let W = 4 * bw + 3 * gap  // 14.08 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 7.2.3 与 7.3.1）*\
      #small[Python 动态语义与大模型变长序列阻碍整图静态提取，算子组合爆炸又令手工改写规则难以穷举]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、捕获与动态形状], [*图捕获与符号形状*],
      [字节码求值与图断裂 \ 运行期守卫微秒核验 \ 符号维度抑制重编译]),
    (1 * (bw + gap), [二、表示与改写基础], [*图级中间表示设计*],
      [纯数据流与状态隔离 \ 符号形状与布局类型 \ 数据流块与安全改写]),
    (2 * (bw + gap), [三、确定性前端变换], [*经典优化与子图替换*],
      [常量折叠、CSE 与 DCE \ 代数化简与算子前移 \ 投影合并与布局转换]),
    (3 * (bw + gap), [四、自动搜索超优化], [*规则生成与部分等价*],
      [小算子规范驱动枚举 \ 指纹快筛与形式证明 \ 局部松弛与校正算子]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([交付\ 纯图], [驱动\ 优化遍], [突破\ 规则库])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[输出结构规整的高层计算图])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 7.3.3 图级算子融合与内存规划*\
      #small[经冗余消除与代数合并后的计算图继续完成跨算子访存融合及全局中间张量的显存生命周期复用]],
    new: false, w: 0.85pt)
})
