// 5.2.2 测量与剖析开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.04
  let gap = 0.56
  let W = 4 * bw + 3 * gap  // 13.84 cm

  unit(draw, (0, 5.05), (W, 6.02),
    align(center)[*问题起点（承接 5.2.1 性能指标与阿姆达尔定律）*\
      #small[理论加速上界依赖准确的耗时占比输入，而异构异步执行、环境抖动与多层软件栈极易造成测量失真]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、量准时间与基准], [*测量与基准测试*],
      [单调时钟与设备流事件 \ 预热稳态与分位数汇报 \ 微基准防消除与标准套件]),
    (1 * (bw + gap), [二、透视主机处理器], [*CPU 剖析与计数器*],
      [插桩开销与硬件事件采样 \ 调用栈聚合与火焰图判读 \ 自顶向下微结构槽位归因]),
    (2 * (bw + gap), [三、串联异构全链路], [*异构时间线剖析*],
      [框架分派至驱动异步发射 \ 主机发射气泡与隐式同步 \ 锁页传输与计算通信重叠]),
    (3 * (bw + gap), [四、下沉设备核函数], [*核函数剖析与调试*],
      [峰值吞吐占比与停顿原因 \ 合并访存效率与溢出检查 \ 越界竞争卫士与异常溯源]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([定位\ 热点], [跨层\ 关联], [深入\ 核内])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[输出定量流量与瓶颈证据])

  unit(draw, (0, 0.08), (W, 1.15),
    align(center)[*衔接 5.2.3 至 5.2.6 性能建模与代码优化*\
      #small[实测稳态延迟、硬件计数器访存流量与停顿归因为屋顶线建模、单核指令优化及通信隐藏提供输入]],
    new: false, w: 0.85pt)
})
