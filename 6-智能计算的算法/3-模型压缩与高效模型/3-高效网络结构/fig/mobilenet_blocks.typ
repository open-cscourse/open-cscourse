// 6.3.3 标准卷积 vs 深度可分离卷积，以及经典沙漏瓶颈 vs 倒置残差线性瓶颈对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.95

  // 左半框：卷积解耦 (0 .. 6.75)
  rect((0, 0), (6.75, 5.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.38, 5.62), anchor: "center", [*空间与通道耦合拆解（MobileNetV1）*])

  // 上排：标准卷积
  unit(draw, (0.22, 3.92), (1.98, 5.12),
    tiny[*输入特征图* \ $H times W$ \ $C_"in"$ 通道], bg: white)
  line((1.98, 4.52), (2.32, 4.52), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (2.32, 3.82), (4.58, 5.22),
    tiny[*标准密集卷积* \ $C_"out"$ 组 $K times K times C_"in"$ \ 空间通道同步混合],
    bg: warn.lighten(90%), c: warn)
  line((4.58, 4.52), (4.92, 4.52), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (4.92, 3.92), (6.53, 5.12),
    tiny[*总乘加量* \ $H W C_"in" C_"out" K^2$], bg: white, c: warn)

  // 下排：深度可分离卷积
  unit(draw, (0.22, 1.68), (1.68, 3.08),
    tiny[*输入特征* \ $H times W$ \ $C_"in"$ 通道], bg: white)
  line((1.68, 2.38), (1.96, 2.38), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (1.96, 1.58), (3.56, 3.18),
    tiny[*逐通道卷积* \ $C_"in"$ 个独立 \ $K times K times 1$ 核 \ 仅提空间局部],
    new: true)
  line((3.56, 2.38), (3.84, 2.38), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (3.84, 1.58), (5.34, 3.18),
    tiny[*逐点卷积* \ $C_"out"$ 个 \ $1 times 1 times C_"in"$ 核 \ 跨通道投影],
    new: true)
  line((5.34, 2.38), (5.60, 2.38), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (5.60, 1.68), (6.53, 3.08),
    tiny[*输出* \ $C_"out"$], bg: white, c: accent)

  unit(draw, (0.22, 0.22), (6.53, 1.25),
    tiny[压缩后相对乘加比 $1 / C_"out" + 1 / K^2$ \ 当 $K=3$ 时参数与算力约降为原来的 $1/8$ 至 $1/9$],
    bg: accent.lighten(93%), c: accent)

  // 右半框：ResNet 沙漏瓶颈 vs MobileNetV2 纺锤形倒置残差 (7.05 .. 13.95)
  rect((7.05, 0), (W, 5.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.50, 5.62), anchor: "center", [*沙漏瓶颈与倒置残差（MobileNetV2）*])

  // ResNet 经典瓶颈（上排：宽 -> 窄 -> 宽）
  content((10.50, 5.10), anchor: "center", tiny[*经典残差瓶颈（宽入—降维卷积—升维宽出，沙漏形）*])
  unit(draw, (7.28, 3.75), (8.60, 4.82), tiny[*宽通道* \ $256$ 维], bg: white)
  line((8.60, 4.28), (8.88, 4.28), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (8.88, 3.90), (10.28, 4.66), tiny[$1 times 1$ 降维 \ $64$ 维+ReLU], bg: white)
  line((10.28, 4.28), (10.56, 4.28), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (10.56, 3.90), (11.96, 4.66), tiny[$3 times 3$ 卷积 \ $64$ 维+ReLU], bg: white)
  line((11.96, 4.28), (12.24, 4.28), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (12.24, 3.75), (13.72, 4.82), tiny[$1 times 1$ 升维 \ $256$ 维相加], bg: white)
  line((7.94, 4.82), (7.94, 4.95), (12.98, 4.95), (12.98, 4.82), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"), mark: arrow(ink))

  // MobileNetV2 倒置残差（下排：窄 -> 宽 -> 窄线性）
  content((10.50, 3.30), anchor: "center", tiny(text(fill: accent)[*倒置残差与线性瓶颈（窄入—升维展开—线性窄出，纺锤形）*]))
  unit(draw, (7.28, 1.82), (8.42, 2.65), tiny[*窄瓶颈* \ $C$ 维], bg: white, c: accent)
  line((8.42, 2.24), (8.68, 2.24), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (8.68, 1.54), (10.16, 2.94), tiny[$1 times 1$ 升维 \ $t C$ 维 \ *+ ReLU6*], new: true)
  line((10.16, 2.24), (10.42, 2.24), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (10.42, 1.54), (11.94, 2.94), tiny[$3 times 3$ 逐通道 \ $t C$ 维 \ *+ ReLU6*], new: true)
  line((11.94, 2.24), (12.20, 2.24), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (12.20, 1.70), (13.72, 2.78), tiny[$1 times 1$ 降维 $C$ \ *线性无激活*], bg: okc.lighten(88%), c: okc, w: 0.9pt)
  line((7.85, 2.65), (7.85, 3.08), (12.96, 3.08), (12.96, 2.78), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.28, 0.22), (13.72, 1.25),
    tiny[高维空间经 ReLU6 仍保留流形结构；窄瓶颈省略非线性 \ 防止低维负半轴截断丢失信息，且省去宽张量跨层驻留],
    bg: okc.lighten(92%), c: okc)
})
