// 6.2.1 字节对编码 BPE 子词合并与自回归采样解码（温度缩放、Top-k 与 Top-p 核采样）全链路图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 上半部 (y: 3.35 .. 5.90): BPE 子词迭代合并与词嵌入映射
  rect((0, 3.35), (13.92, 5.90), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((6.96, 5.56), anchor: "center", [*（a）字节级 BPE 子词合并压缩与输入词嵌入映射*])

  unit(draw, (0.25, 3.62), (3.08, 5.15),
    tiny[*原始 UTF-8 字节流*\ 拆为 256 个基础字节\ `l` `o` `w` `e` `r`\ 零未知词元但序列过长],
    bg: white)

  line((3.08, 4.38), (3.52, 4.38), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (3.52, 3.62), (7.06, 5.15),
    tiny[*迭代合并最高频相邻对*\ 第 1 轮合并 `l` + `o` $->$ `lo`\ 第 2 轮合并 `lo` + `w` $->$ `low`\ 高频成整词，罕见词留词根],
    new: true)

  line((7.06, 4.38), (7.50, 4.38), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.50, 3.62), (10.48, 5.15),
    tiny[*整数词元序列*\ 查词表映射为编号\ $[1428, 319]$\ 兼顾压缩率与词表规模],
    bg: white)

  line((10.48, 4.38), (10.92, 4.38), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (10.92, 3.62), (13.67, 5.15),
    tiny[*嵌入矩阵查表*\ $E in RR^(|V| times d_"model")$\ 转为连续隐向量\ 送入 $L$ 层解码器],
    bg: accent.lighten(93%), c: accent)

  // 下半部 (y: 0.0 .. 3.05): 自回归语言模型头部输出与概率截断采样闭环
  rect((0, 0), (13.92, 3.05), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((6.96, 2.72), anchor: "center", [*（b）自回归下一词元预测与温度缩放、Top-$k$ 及 Top-$p$ 核采样闭环*])

  let steps = (
    (0.25, 2.95, [*词表对数几率*], [顶层隐状态乘输出头\ 得未归一向量 $z in RR^(|V|)$], false),
    (3.38, 6.10, [*温度缩放 $z slash tau$*], [$tau < 1$ 锐化峰值保确定性\ $tau > 1$ 平坦分布增多样性], true),
    (6.53, 10.18, [*Top-$k$ 与 Top-$p$ 核截断*], [按概率降序累加至阈值 $p$\ 裁除长尾低概率噪声候选], true),
    (10.61, 13.67, [*重归一化与随机抽样*], [保留候选概率重新归一\ 抽出 $x_(t+1)$ 追加回前缀], false),
  )

  for (x0, x1, ttl, desc, is_new) in steps {
    unit(draw, (x0, 0.88), (x1, 2.34),
      align(center)[#tiny(ttl) \ #v(2pt) #tiny(desc)],
      new: is_new)
  }

  line((2.95, 1.61), (3.38, 1.61), stroke: 0.8pt + accent, mark: arrow(accent))
  line((6.10, 1.61), (6.53, 1.61), stroke: 0.8pt + accent, mark: arrow(accent))
  line((10.18, 1.61), (10.61, 1.61), stroke: 0.8pt + accent, mark: arrow(accent))

  line((12.14, 0.88), (12.14, 0.35), (1.60, 0.35), (1.60, 0.88), stroke: 0.8pt + warn, mark: arrow(warn))
  content((6.96, 0.54), anchor: "center", tiny(text(fill: warn)[自回归生成循环直至采样出结束符 `<eos>` 或达到最大生成长度上限]))
})
