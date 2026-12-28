// 7.4.4 访存受限核函数与常用算子开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.22 cm

  unit(draw, (0, 5.05), (W, 6.02),
    align(center)[*问题起点（承接 5.2.3 与 7.4.1 屋顶线左斜坡区，对照 7.4.2 至 7.4.3 计算密集算子）*\
      #small[激活、归一化与损失等算子算术强度常低于 $1 thin "FLOP/Byte"$，性能受限于片外显存带宽与微核启动延迟]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、用满显存带宽], [*访存合并与归约范式*],
      [向量化合并与消中间落地 \ 无发散折半与线程束洗牌 \ Brent 定理与线程粗化]),
    (1 * (bw + gap), [二、消除发射气泡], [*持久网格与软件流水*],
      [微秒级核函数发射瓶颈 \ 常驻网格跨步循环与图录制 \ 寄存器预取与带宽剖析]),
    (2 * (bw + gap), [三、高频算子融合], [*归一化与流式损失*],
      [SwiGLU 与在线 Softmax \ Welford 与残差 RMSNorm \ 流式交叉熵与反向重算]),
    (3 * (bw + gap), [四、模板与子字节], [*代码生成与量化融合*],
      [逐点表达式自动代码生成 \ W4A16 紧凑字节位打包 \ 无分支寄存器即时反量化]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([跨块\ 调度], [片上\ 融合], [特化\ 解包])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[奠定块语言与注意力核函数基础])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 7.4.5 块级核函数语言与 7.4.6 分块注意力核函数*\
      #small[在线归约、片上融合与持久化调度直接支撑 Triton 自动代码生成及 FlashAttention 在线重缩放机制]],
    new: false, w: 0.85pt)
})
