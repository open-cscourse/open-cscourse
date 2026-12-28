// 1.2.6 踪迹与执行驱动对比及 SimPoint 基本块向量聚类预热采样评估图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.16

  // 上半部：踪迹驱动与执行驱动对比
  unit(draw, (0.05, 4.15), (6.85, 5.52),
    align(center)[*踪迹驱动仿真（Trace-Driven）*\ #v(2pt)
      #tiny[先用功能模拟器离线录制固定指令或访存地址踪迹文件\ 时序模型单向读取回放，轻量快速但缺失错路径与锁争用反馈]],
    bg: grey.lighten(38%), c: ink, w: 0.8pt)

  unit(draw, (7.30, 4.15), (W, 5.52),
    align(center)[#text(fill: accent)[*执行驱动仿真（Execution-Driven，如 gem5）*] \ #v(2pt)
      #tiny[功能执行与微结构时序在线闭环耦合推进\ 精确捕获分支推测错路径污染缓存及多核原子锁竞争先后次序]],
    new: true, w: 0.85pt)

  // 下半部大框：SimPoint 统计采样与预热流程
  rect((0.05, 0.18), (W, 3.82), radius: 0.12, fill: white, stroke: 0.85pt + ink)
  content((7.10, 3.55), anchor: "center", small[*百亿指令负载的阶段性聚类采样（SimPoint）与检查点预热测量*])

  // 第一行：全程序区间切分与 BBV 聚类
  let segs = (
    (0.35, 2.15, grey.lighten(30%), ink, [区间 `I1`\ 初始化阶段]),
    (2.25, 4.05, accent.lighten(86%), accent, [区间 `I2` ★\ 矩阵乘热点]),
    (4.15, 5.95, accent.lighten(92%), ink, [区间 `I3`\ 相似计算相]),
    (6.05, 7.85, warn.lighten(88%), warn, [区间 `I4` ★\ 规约访存相]),
    (7.95, 9.75, accent.lighten(92%), ink, [区间 `I5`\ 相似计算相]),
  )
  for (x1, x2, bg_c, st_c, txt) in segs {
    unit(draw, (x1, 2.38), (x2, 3.22), tiny(txt), bg: bg_c, c: st_c, w: 0.75pt)
  }

  unit(draw, (10.25, 2.38), (13.88, 3.22),
    align(center)[#tiny[*基本块向量 `BBV` 聚类*\ 选出代表切片与权重 $w_k$]],
    new: true, w: 0.8pt)
  line((9.75, 2.80), (10.25, 2.80), stroke: 0.8pt + accent, mark: arrow(accent))

  // 向下箭头指向单个采样点三段展开
  line((3.15, 2.38), (2.00, 1.62), stroke: 0.8pt + accent, mark: arrow(accent))
  line((6.95, 2.38), (2.00, 1.62), stroke: 0.8pt + warn, mark: arrow(warn))

  // 第二行：三段式恢复、预热、详细测量
  unit(draw, (0.35, 0.42), (3.95, 1.60),
    align(center)[*1. 加载架构检查点*\ #tiny[瞬间恢复 `PC`、寄存器与\ 内存快照，省去前序空跑]],
    bg: grey.lighten(38%), c: ink, w: 0.8pt)

  unit(draw, (4.40, 0.42), (8.65, 1.60),
    align(center)[#text(fill: warn)[*2. 微结构预热窗口（Warm-up）*]\ #tiny[填充原本冷空的多级缓存与\ 分支预测表，消除冷启动失真]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)

  unit(draw, (9.10, 0.42), (13.88, 1.60),
    align(center)[#text(fill: ok_c)[*3. 详细周期测量与加权还原*]\ #tiny[乱序模型实测采样点 $"CPI"_k$\ 按 $sum w_k dot "CPI"_k$ 还原总耗时]],
    bg: ok_c.lighten(92%), c: ok_c, w: 0.85pt)

  line((3.95, 1.01), (4.40, 1.01), stroke: 0.85pt + warn, mark: arrow(warn))
  line((8.65, 1.01), (9.10, 1.01), stroke: 0.85pt + ok_c, mark: arrow(ok_c))
})
