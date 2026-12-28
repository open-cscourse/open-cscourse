// 常驻持久化巨型核函数与 Mirage 三层分层图空间核函数超优化示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  // 左侧 逐算子发射对比常驻持久化巨型核函数（宽 6.85 cm，内框宽 6.30 cm，每行 <= 21 字）
  rect((0, 0.55), (6.85, 6.45), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((3.425, 6.10), anchor: "center", [*逐算子发射演进至常驻巨型核函数*])

  unit(draw, (0.28, 4.15), (6.57, 5.70),
    tiny[*传统多核函数串行启动（小批次解码瓶颈）*\ 归一化 $->$ 全局屏障 $->$ 注意力 $->$ 屏障 $->$ 通信\ 每次算子切换均承受主机驱动发射延迟、\ 尾块排空等待以及中间激活的片外显存往返],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  line((3.425, 4.15), (3.425, 3.55), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.55, 3.85), anchor: "west", tiny(text(fill: accent)[全层算子与通信融为一体]))

  unit(draw, (0.28, 0.82), (6.57, 3.55),
    tiny[*持久化巨型核函数（Persistent Megakernel）*\ 按物理流式多处理器数启动常驻块，全程不退回\ 依托片上原子计数器维护细粒度分块依赖图\ 前序矩阵乘刚产出一个分块即由后续算子接力\ 核内借对称显存指针直接推送跨卡归约分块\ 实现计算与多卡集合通信的块级流水重叠],
    new: true, w: 0.85pt)

  // 右侧 Mirage 三层分层图空间与概率指纹超优化（宽 6.85 cm，内框宽 6.30 cm）
  let dx = 7.25
  rect((dx, 0.55), (W, 6.45), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((dx + 3.425, 6.10), anchor: "center", text(fill: accent)[*Mirage 三层分层图与概率指纹超优化*])

  unit(draw, (dx + 0.28, 4.80), (dx + 6.57, 5.70),
    tiny[*第一层 内核级计算图（Kernel Graph）*\ 描述片外全局张量变换与跨算子融合边界],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (dx + 0.28, 3.62), (dx + 6.57, 4.52),
    tiny[*第二层 线程块级分块图（Block Graph）*\ 搜索共享内存循环切分与跨归约延迟缩放],
    new: true, w: 0.8pt)

  unit(draw, (dx + 0.28, 2.44), (dx + 6.57, 3.34),
    tiny[*第三层 线程级寄存器图（Thread Graph）*\ 编排寄存器片段内逐元素缩放与局部累加],
    bg: white, c: accent, w: 0.8pt)

  line((dx + 3.425, 4.80), (dx + 3.425, 4.52), stroke: 0.75pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.6))
  line((dx + 3.425, 3.62), (dx + 3.425, 3.34), stroke: 0.75pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.6))
  line((dx + 3.425, 2.44), (dx + 3.425, 2.12), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (dx + 0.28, 0.82), (dx + 6.57, 2.12),
    tiny[*有限域 $ZZ_p$ 概率指纹等价校验*\ 模素数随机整数求值，微秒级筛除不等价图\ 规避浮点舍入误判，自动发掘跨层融合核函数],
    bg: white, c: ink, w: 0.8pt)

  content((W / 2, 0.18), anchor: "center",
    small[持久化巨型核函数消除算子切换与通信壁垒；三层图超优化借代数搜索自动发掘跨层融合核函数])
})
