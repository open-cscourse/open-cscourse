// 6.2.1 三类 Transformer 宏观架构与注意力可见性掩码矩阵对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  let cw = 4.38
  let gap = 0.39
  // 3 * 4.38 + 2 * 0.39 = 13.92 cm

  let draw_mask(ox, oy, cell, mode) = {
    let toks = ([$t_1$], [$t_2$], [$t_3$], [$t_4$])
    for i in range(4) {
      content((ox + (i + 0.5) * cell, oy + 4 * cell + 0.18), anchor: "center", tiny(toks.at(i)))
      content((ox - 0.22, oy + (3.5 - i) * cell), anchor: "center", tiny(toks.at(i)))
    }
    for r in range(4) {
      for c in range(4) {
        let vis = if mode == "bi" { true } else { c <= r }
        let x0 = ox + c * cell
        let y0 = oy + (3 - r) * cell
        rect((x0, y0), (x0 + cell, y0 + cell),
          fill: if vis { accent.lighten(75%) } else { grey },
          stroke: 0.6pt + ink.lighten(30%))
        content((x0 + cell / 2, y0 + cell / 2), anchor: "center",
          tiny(if vis { [1] } else { [$-infinity$] }))
      }
    }
  }

  // 第一栏: 仅编码器 Encoder-only
  let x1 = 0.0
  rect((x1, 0), (x1 + cw, 6.28), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((x1 + cw / 2, 5.95), anchor: "center", [*仅编码器（Encoder-only）*])
  content((x1 + cw / 2, 5.54), anchor: "center", tiny[代表模型为 BERT 与 RoBERTa])

  draw_mask(x1 + 1.12, 2.80, 0.57, "bi")
  content((x1 + cw / 2, 2.45), anchor: "center", tiny(text(fill: accent)[*全连通双向可见矩阵*]))

  unit(draw, (x1 + 0.22, 0.25), (x1 + cw - 0.22, 2.12),
    tiny[每位置同时汇聚左右双向上下文 \ 预训练靠随机掩码词元填空重建 \ 擅长序列分类与稠密向量检索 \ 缺乏天然自回归逐词生成机制],
    bg: white)

  // 第二栏: 编码器—解码器 Encoder-Decoder
  let x2 = cw + gap
  rect((x2, 0), (x2 + cw, 6.28), radius: 0.12, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((x2 + cw / 2, 5.95), anchor: "center", [*编码器—解码器架构*])
  content((x2 + cw / 2, 5.54), anchor: "center", tiny[代表模型为原始 Transformer 与 T5])

  let sc = 0.34
  for r in range(4) {
    for c in range(4) {
      let lx = x2 + 0.28 + c * sc
      let ly = 3.32 + (3 - r) * sc
      rect((lx, ly), (lx + sc, ly + sc), fill: accent.lighten(75%), stroke: 0.5pt + ink.lighten(35%))
    }
  }
  content((x2 + 0.28 + 2 * sc, 3.00), anchor: "center", tiny[编码双向])

  line((x2 + 1.74, 4.00), (x2 + 2.64, 4.00), stroke: 0.8pt + warn, mark: arrow(warn))
  content((x2 + 2.19, 4.46), anchor: "center", align(center, tiny(text(fill: warn)[交叉\ 注意力])))

  for r in range(4) {
    for c in range(4) {
      let vis = c <= r
      let rx = x2 + 2.74 + c * sc
      let ry = 3.32 + (3 - r) * sc
      rect((rx, ry), (rx + sc, ry + sc),
        fill: if vis { accent.lighten(75%) } else { grey },
        stroke: 0.5pt + ink.lighten(35%))
    }
  }
  content((x2 + 2.74 + 2 * sc, 3.00), anchor: "center", tiny[解码因果])
  content((x2 + cw / 2, 2.45), anchor: "center", tiny(text(fill: accent)[*源端双向编码加目标端因果交叉*]))

  unit(draw, (x2 + 0.22, 0.25), (x2 + cw - 0.22, 2.12),
    tiny[编码器双向理解源端输出记忆 \ 解码器经交叉注意力读编码输出 \ 契合翻译与摘要等条件转换任务 \ 参数拆分两套骨干且扩展受限],
    bg: white)

  // 第三栏: 仅解码器 Decoder-only
  let x3 = 2 * (cw + gap)
  rect((x3, 0), (x3 + cw, 6.28), radius: 0.12, fill: accent.lighten(95%), stroke: 0.9pt + accent)
  content((x3 + cw / 2, 5.95), anchor: "center", text(fill: accent)[*仅解码器（Decoder-only）*])
  content((x3 + cw / 2, 5.54), anchor: "center", tiny[代表模型为 GPT、Llama 与 DeepSeek])

  draw_mask(x3 + 1.12, 2.80, 0.57, "causal")
  content((x3 + cw / 2, 2.45), anchor: "center", tiny(text(fill: accent)[*统一下三角因果掩码矩阵*]))

  unit(draw, (x3 + 0.22, 0.25), (x3 + cw - 0.22, 2.12),
    tiny[位置 $i$ 仅观测不超过 $i$ 的前缀 \ 每词元同步提供下一词监督信号 \ 参数汇聚单一骨干无冗余交叉层 \ 统一文本续写、对话与上下文学习],
    new: true)
})
