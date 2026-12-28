// 大词表全量对数几率显存爆炸对比分块流式在线交叉熵与反向轻量重算数据流。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左半栏：全量对数几率矩阵落地 HBM 爆炸
  unit(draw, (0, 0.10), (6.55, 5.75), [], bg: warn.lighten(95%), c: warn, w: 0.8pt)
  content((3.28, 5.44), anchor: "center", small(text(fill: warn)[*朴素全词表实例化（显存峰值爆炸）*]))

  unit(draw, (0.35, 4.25), (6.20, 5.10),
    tiny[隐状态 $H$（$32768 times 4096$） \ 乘完整词表投影权重 $W^T$（词表 $V$ 达 $128256$）], bg: white, c: warn)
  line((3.28, 4.25), (3.28, 3.82), stroke: 0.75pt + warn, mark: arrow(warn))

  unit(draw, (0.35, 2.32), (6.20, 3.80),
    tiny[*片外 HBM 落地全量对数几率张量 $Z$* \
      形状 $32768 times 128256$，单张量占约 $15.7 thin "GiB"$ \
      反向若保存全量概率矩阵 $P$ 再耗约 $15.7 thin "GiB"$], bg: warn.lighten(84%), c: warn, w: 0.9pt)
  line((3.28, 2.32), (3.28, 1.90), stroke: 0.75pt + warn, mark: arrow(warn))

  unit(draw, (0.35, 0.38), (6.20, 1.88),
    tiny[独立启动 Softmax 与负对数似然核函数 \
      数十吉字节中间数据冲刷片外显存总线 \
      极易在模型输出头直接触发显存溢出], bg: white, c: warn)

  // 右半栏：分块流式在线交叉熵与梯度同步累积
  unit(draw, (6.90, 0.10), (W, 5.75), [], bg: accent.lighten(94%), c: accent, w: 0.85pt)
  content((10.55, 5.44), anchor: "center", small(text(fill: accent)[*词表分块流式在线交叉熵（零巨型中间张量）*]))

  unit(draw, (7.25, 4.25), (13.85, 5.10),
    tiny[沿词表维切成子块 $B_V$（如 $2048$ 或 $4096$） \ 流式加载当前词表权重子块 $W_c$], bg: white, c: accent)
  line((10.55, 4.25), (10.55, 3.82), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.25, 2.32), (13.85, 3.80),
    tiny[*片上局部对数几率块 $Z_c$ 与在线统计量递推* \
      更新全局上界 $m'$，按 $exp(m - m')$ 修正分母 $d'$ \
      同步重缩放累积加权权重和求梯度，用毕即弃 $Z_c$], new: true)
  line((10.55, 2.32), (10.55, 1.90), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.25, 0.38), (13.85, 1.88),
    tiny[*显存与反向核函数收益* \
      峰值缓冲区从十余吉字节骤降至兆字节级 \
      反向核函数片上重算轻量指数与门控以省带宽], bg: okc.lighten(88%), c: okc)
})
