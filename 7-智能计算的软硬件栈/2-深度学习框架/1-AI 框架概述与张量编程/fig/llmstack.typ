// 大模型软件栈的今日分工。三类上层系统各自解决训练与服务里的一类问题，它们都建在
// 同一层编程框架之上，而性能关键的那几个算子又绕过框架直接交给专门写的核函数。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let col(x, wd, title, body) = {
    unit(draw, (x, 3.1), (x + wd, 4.1), align(center)[#title \ #tiny(body)])
  }
  col(0.0, 3.3, [预训练], [并行策略的切分与编排\ Megatron-LM、Accelerate])
  col(3.6, 3.3, [后训练], [采样、打分与更新的数据流\ OpenRLHF、veRL])
  col(7.2, 3.3, [推理服务], [批调度与键值缓存\ vLLM、SGLang])
  for x in (1.65, 5.25, 8.85) {
    line((x, 3.1), (x, 2.6), stroke: 0.9pt + ink, mark: arrow(ink))
  }
  unit(draw, (0, 1.6), (10.5, 2.6),
    align(center)[#text(fill: accent)[*编程框架（本小节）*] \
      #small[张量、模块与训练循环、设备抽象与算子接入]], new: true)
  line((5.25, 1.6), (5.25, 1.15), stroke: 0.9pt + ink, mark: arrow(ink))
  unit(draw, (0, 0.3), (10.5, 1.15),
    align(center)[编译器与算子库（7.3、7.4） \
      #small[图改写与代码生成，以及针对矩阵乘、注意力等优化的专用核函数]])
  // 绕过框架的那条路
  line((10.3, 3.1), (11.1, 3.1), (11.1, 0.7), (10.6, 0.7),
    stroke: (paint: warn, thickness: 0.9pt, dash: "dashed"), mark: arrow(warn))
  content((11.25, 1.9), anchor: "west", tiny(text(fill: warn)[
    性能关键的\ 算子直接调\ 用核函数]))
})
