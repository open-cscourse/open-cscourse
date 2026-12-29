// 9.2.4 纳米孔 ReadUntil 自适应采样实时闭环与原始离子电流信号直接映射对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  unit(draw, (0, 4.90), (W, 5.74),
    align(center)[*纳米孔测序仪 ReadUntil 自适应采样实时闭环（在单链 DNA 刚进孔前几百碱基内毫秒级拒测宿主分子）*\
      #tiny[临床感染样本常含 `99%` 人类宿主 DNA 与不足 `1%` 稀缺病原体，早一秒反转单孔电压弹出宿主即可将物理测序通量集中于靶标分子]],
    bg: accent.lighten(92%), c: accent, w: 0.85pt)

  // 左侧传感器现场
  unit(draw, (0, 1.50), (2.95, 4.64),
    align(center)[*纳米孔物理阵列*\ #v(3pt)
      #tiny[`512` 至数千并发孔道\ 单链穿孔 `450 bp/s`\ 传感器采样 `4 kHz`\ #v(3pt)
      实时吐出皮安级\ 阶梯波动电流波形\ （Raw Squiggle）]],
    bg: grey.lighten(35%), c: ink)

  // 上支路 传统 Basecalling 慢路径
  line((2.95, 3.80), (3.40, 3.92), stroke: 0.85pt + warn, mark: arrow(warn))
  unit(draw, (3.40, 3.18), (10.70, 4.64),
    align(center)[#text(fill: warn)[*传统两段式路径 神经网络碱基识别加字符串比对*]\ #v(2pt)
      #tiny[攒满长信号块跑神经网络转译为 `FASTQ` 文本，再查字符串索引\
      便携边缘端高并发排队延迟达 `4.50 s`（`2025 bp` 已穿孔），富集仅 `3.48` 倍]],
    bg: warn.lighten(92%), c: warn)
  line((10.70, 3.92), (11.15, 3.80), stroke: 0.85pt + warn, mark: arrow(warn))

  // 下支路 原始信号直配快路径
  line((2.95, 2.34), (3.40, 2.22), stroke: 0.85pt + safe, mark: arrow(safe))
  unit(draw, (3.40, 1.50), (10.70, 2.96),
    align(center)[#text(fill: safe)[*跨层直配路径 跳过碱基识别直接哈希映射电流（RawHash）*]\ #v(2pt)
      #tiny[流式阶梯分割求均值，经统计归一化消除孔间漂移，再经标量量化\
      直接生成信号哈希种子查预建索引，仅 `0.40 s`（`180 bp`）即判定宿主]],
    bg: safe.lighten(92%), c: safe)
  line((10.70, 2.22), (11.15, 2.34), stroke: 0.85pt + safe, mark: arrow(safe))

  // 右侧电压反转执行闭环
  unit(draw, (11.15, 1.50), (W, 4.64),
    align(center)[*ReadUntil 闭环控制*\ #v(3pt)
      #tiny[命中人类宿主索引则\ 立即对该单孔施加\ *反向偏置电压*\ `0.20 s` 弹出当前链\ #v(3pt)
      若判定为病原体则\ 保持正向电压测完\ *有效富集 `11.78` 倍*]],
    bg: gold.lighten(91%), c: gold)

  // 回馈控制箭头
  line((12.62, 1.50), (12.62, 1.06), (1.47, 1.06), (1.47, 1.50), stroke: 0.80pt + accent, mark: arrow(accent))
  content((7.05, 1.24), anchor: "center", tiny(text(fill: accent)[*单孔独立电压反转指令实时回传纳米孔阵列专用集成电路（释放孔道立即捕获下一条分子）*]))

  unit(draw, (0, 0.08), (W, 0.84),
    align(center)[#tiny[*跨层接口消解启示* `FASTQ` 文本只是人为设定的软件中间格式，当中间转换本身成为实时与能效瓶颈时，直接将算法建立在传感器原生信号空间上可收获数量级突破]],
    bg: purple.lighten(93%), c: purple, w: 0.75pt)
})
