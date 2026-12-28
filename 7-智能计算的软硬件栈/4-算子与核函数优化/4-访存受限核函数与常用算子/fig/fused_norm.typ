// 未融合多核函数显存往返对比残差加法原位融合 RMSNorm / Welford 单遍在线归约数据流。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左半栏：未融合残差加法 + 多遍归一化（反复读写片外 HBM）
  unit(draw, (0, 0.10), (6.80, 5.75), [], bg: warn.lighten(95%), c: warn, w: 0.8pt)
  content((3.40, 5.44), anchor: "center", small(text(fill: warn)[*未融合多核函数串联（多次片外显存往返）*]))

  unit(draw, (0.35, 4.40), (3.25, 5.10), tiny[片外 HBM 读 $x, r$ \ 写回更新残差 $h$], bg: white, c: warn)
  unit(draw, (3.55, 4.40), (6.45, 5.10), tiny[核函数一 \ 逐元素残差相加], bg: warn.lighten(85%), c: warn)
  line((3.25, 4.75), (3.55, 4.75), stroke: 0.75pt + warn, mark: arrow(warn))

  line((3.40, 4.40), (3.40, 3.96), stroke: 0.75pt + warn, mark: arrow(warn))
  unit(draw, (0.35, 3.04), (3.25, 3.94), tiny[片外 HBM 重读 $h$ \ 写回均方或均值方差], bg: white, c: warn)
  unit(draw, (3.55, 3.04), (6.45, 3.94), tiny[核函数二 \ 行级统计量归约], bg: warn.lighten(85%), c: warn)
  line((3.25, 3.49), (3.55, 3.49), stroke: 0.75pt + warn, mark: arrow(warn))

  line((3.40, 3.04), (3.40, 2.58), stroke: 0.75pt + warn, mark: arrow(warn))
  unit(draw, (0.35, 1.64), (3.25, 2.56), tiny[片外 HBM 三读 $h, w$ \ 最终写回归一化 $y$], bg: white, c: warn)
  unit(draw, (3.55, 1.64), (6.45, 2.56), tiny[核函数三 \ 缩放平移写回], bg: warn.lighten(85%), c: warn)
  line((3.25, 2.10), (3.55, 2.10), stroke: 0.75pt + warn, mark: arrow(warn))

  unit(draw, (0.35, 0.35), (6.45, 1.32),
    tiny[每元素跨片外总线往返高达 $7$ 至 $9$ 次 \ 带宽耗尽且启动三次微秒级核函数], bg: warn.lighten(86%), c: warn)

  // 右半栏：残差融合 RMSNorm / Welford 单遍片上驻留核函数
  unit(draw, (7.20, 0.10), (W, 5.75), [], bg: accent.lighten(94%), c: accent, w: 0.85pt)
  content((10.70, 5.44), anchor: "center", small(text(fill: accent)[*残差原位融合归一化（单趟片外读写）*]))

  unit(draw, (7.50, 4.40), (13.90, 5.10),
    tiny[片外 HBM 单趟合并读取 $x$、旧残差 $r$ 与权重 $w$], bg: white, c: accent)
  line((10.70, 4.40), (10.70, 3.98), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.50, 2.75), (13.90, 3.95),
    tiny[*线程寄存器与线程束洗牌片上融合区* \
      求残差和 $h$ 常驻寄存器，累计平方和或 Welford 状态 \
      经线程束洗牌合并统计量并广播均方根倒数], new: true)
  line((10.70, 2.75), (10.70, 2.34), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.50, 1.60), (13.90, 2.32),
    tiny[片外 HBM 单趟合并写出新残差流 $h$ 与输出 $y$], bg: white, c: okc)

  unit(draw, (7.50, 0.35), (13.90, 1.32),
    tiny[片外流量压至理论下界（读 $2$ 写 $2$ 加小权重） \ 有效算术强度翻倍且仅发射 $1$ 个核函数],
    bg: okc.lighten(88%), c: okc)
})
