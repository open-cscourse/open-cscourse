// 5.2.5 单核代码优化开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.08
  let gap = 0.88
  let W = 3 * bw + 2 * gap  // 14.00 cm

  unit(draw, (0, 5.16), (W, 6.18),
    align(center)[*问题起点（承接 5.2.3 算力子天花板与 5.2.4 五步受控优化闭环）*\
      #small[工作集驻留片上缓存越过平衡点后，消除编译器保守假设与微结构依赖停顿，将单核吞吐从 1.5 推向 96 GFLOP/s]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.16), (bw / 2, 4.50), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、障碍与标尺], [*编译器障碍与循环度量*],
      [内存别名重叠与指针无别名契约 \ 函数调用副作用与内联纯化外提 \ 线性拟合每元素周期数与双界推导]),
    (1 * (bw + gap), [二、并行与向量], [*循环展开与指令级并行*],
      [单累加器展开与浮点非结合律壁垒 \ 多路累加重新结合与利特尔饱和界 \ 八路向量归约与寄存器溢出拐点]),
    (2 * (bw + gap), [三、控制与调优], [*分支、汇编与自动调优*],
      [随机分支冲刷惩罚与无分支谓词化 \ 反汇编内层循环寄存器与溢出核验 \ 参数化核函数生成与经验式自动调优]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.26), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 4.02),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([破除\ 依赖], [控制与\ 调优])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.06, 2.91), (x_to - 0.06, 2.91), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.38), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.16), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.16, 1.48), anchor: "east", tiny[组装高性能寄存器微核])

  unit(draw, (0, 0.08), (W, 1.14),
    align(center)[*衔接 5.2.6 缓存局部性与多核通信优化、7.3.4 张量程序自动调优与 7.4 算子核函数优化*\
      #small[单核计算微核逼近 96 GFLOP/s 峰值后，配合多级缓存分块与十六核无争用扩展即可抵达 1536 GFLOP/s 整机屋顶]],
    new: false, w: 0.85pt)
})
