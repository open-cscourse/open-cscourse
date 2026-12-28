// 5.2.3 标准稠密解码器层参数与运算流向及训练、预填充、解码访存对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  let W = 13.92
  unit(draw, (0, 5.42), (W, 6.26),
    align(center)[*单层稠密解码器张量流向（输入批次 $B$、序列长 $S$、隐藏维 $d$，词元总数 $T = B S$）*\
      #tiny[非嵌入参数 $N_"layer" = 4 d^2 + 8 d^2 = 12 d^2$，每参数每词元前向 $2$ 次、反向 $4$ 次运算，单步合计 $6$ 次]],
    new: true, w: 0.85pt)

  // 中排: 单层内部 4 个计算阶段横向流水线 y in [3.12, 5.05]
  let stages = (
    (0.00, 3.02, [输入激活 $X$], [形状 $T times d$ \ BF16 占 $2 T d$ 字节 \ 归一化零头可略], white, ink),
    (3.42, 6.62, [注意力线性投影], [$W_Q, W_K, W_V, W_O$ \ 参数量 $4 d^2$ \ 前向运算 $8 T d^2$], accent.lighten(90%), accent),
    (7.02, 10.30, [序列两两自注意力], [$Q K^top$ 与 $A V$ 矩阵乘 \ 无权重参数（$0$） \ 全矩阵前向 $4 B S^2 d$], gold.lighten(91%), gold),
    (10.70, 13.92, [前馈网络子层 FFN], [升维门控与降维矩阵 \ 参数量 $8 d^2$ \ 前向运算 $16 T d^2$], okcol.lighten(91%), okcol),
  )

  for (x1, x2, title, detail, bgc, sc) in stages {
    unit(draw, (x1, 3.12), (x2, 5.05),
      align(center)[#text(fill: sc)[*#title*] \ #v(3pt) #tiny(detail)],
      bg: bgc, c: sc, w: 0.85pt)
  }

  for (xa, xb) in ((3.02, 3.42), (6.62, 7.02), (10.30, 10.70)) {
    line((xa + 0.03, 4.08), (xb - 0.03, 4.08), stroke: 0.85pt + ink, mark: arrow(ink))
  }

  // 底排: 三种运行模态的访存与计算强度账本 (3 列 x 4.38 cm + 2 x 0.39 cm = 13.92 cm)
  let cw = 4.38
  let cg = 0.39

  unit(draw, (0 * (cw + cg), 0.14), (0 * (cw + cg) + cw, 2.74),
    align(center)[#text(fill: purple)[*混合精度训练与激活重计算*] \ #v(2pt)
      #tiny[每参数静态显存共 $16$ B \ BF16 权重 $2$ B 加梯度 $2$ B \ FP32 主副本 $4$ B 加动量方差 $8$ B \ 单步最小运算 $6 N D_"step" +$ 注意力项 \ 全量激活重计算实跑约 $8 N D_"step"$]],
    bg: purple.lighten(93%), c: purple, w: 0.8pt)

  unit(draw, (1 * (cw + cg), 0.14), (1 * (cw + cg) + cw, 2.74),
    align(center)[#text(fill: okcol)[*推理预填充阶段（Prefill）*] \ #v(2pt)
      #tiny[整段提示词 $T = B S_"prompt"$ 并行入卡 \ 每层 $2 N_"layer"$ 字节权重仅读一次 \ 完成 $2 T N_"layer"$ 次乘加运算 \ 线性层强度 $I approx B S_"prompt"$ FLOP/B \ 轻松越过平衡点，落入算力平顶区]],
    bg: okcol.lighten(92%), c: okcol, w: 0.8pt)

  unit(draw, (2 * (cw + cg), 0.14), (2 * (cw + cg) + cw, 2.74),
    align(center)[#text(fill: warn)[*推理逐词元解码（Decode）*] \ #v(2pt)
      #tiny[每步仅推进 $B$ 个新词元（$T = B$） \ 线性权重计算强度跌至约 $B$ FLOP/B \ 另须读取历史键值缓存 $4 L B S d$ 字节 \ 对应注意力运算 $4 L B S d$，强度恒约 $1$ \ 批处理难救长上下文缓存带宽瓶颈]],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)
})
