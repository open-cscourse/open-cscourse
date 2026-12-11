// L0C 与 TPU v1 累加存储的对照：两者每拍产出的部分和一样多，容量却差 16 倍。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：达芬奇的 L0C
  content((3.0, 5.6), strong(small[达芬奇的 L0C]))
  unit(draw, (0.6, 4.4), (5.4, 5.0), small[16³ Cube], new: true)
  line((3.0, 4.4), (3.0, 3.9), stroke: 0.9pt + accent, mark: arrow(accent))
  content((3.1, 4.15), anchor: "west", text(size: 5.5pt)[每拍 256 个 32 位部分和，合 1 KB])
  rect((0.6, 2.2), (5.4, 3.9), radius: 0.12, stroke: 1pt + accent, fill: accent.lighten(92%))
  content((3.0, 3.72), text(size: 5.5pt)[L0C 256 KB，装得下 256 个 16×16 的分块])
  for r in range(2) {
    for c in range(8) {
      rect((1.1 + c * 0.44, 2.5 + r * 0.44), (1.1 + c * 0.44 + 0.36, 2.5 + r * 0.44 + 0.36),
        fill: accent.lighten(72%), stroke: 0.4pt + accent)
    }
  }
  content((4.75, 2.86), anchor: "west", text(size: 5pt)[…])
  line((3.0, 2.2), (3.0, 1.7), stroke: 0.9pt + accent, mark: arrow(accent))
  content((3.1, 1.95), anchor: "west", text(size: 5.5pt)[出 L0C 的路上转成 FP16 并做激活])
  unit(draw, (0.6, 1.1), (5.4, 1.7), small[统一缓冲], new: true)
  content((3.0, 0.7), text(size: 5.5pt)[一次累加最多覆盖 256×256 个输出元素])
  // 右：TPU v1 的累加存储
  content((10.4, 5.6), strong(small[TPU v1 的累加存储]))
  unit(draw, (8.0, 4.4), (12.8, 5.0), small[256×256 脉动阵列])
  line((10.4, 4.4), (10.4, 3.9), stroke: 0.9pt + ink, mark: arrow(ink))
  content((10.5, 4.15), anchor: "west", text(size: 5.5pt)[每拍 256 个 32 位部分和，合 1 KB])
  rect((8.0, 2.2), (12.8, 3.9), radius: 0.12, stroke: 1pt + ink, fill: grey)
  content((10.4, 3.72), text(size: 5.5pt)[4 MiB，装得下 4096 行，每行 256 个 32 位值])
  for r in range(4) {
    rect((8.5, 2.45 + r * 0.3), (12.3, 2.45 + r * 0.3 + 0.2), fill: luma(205), stroke: 0.4pt + ink)
  }
  line((10.4, 2.2), (10.4, 1.7), stroke: 0.9pt + ink, mark: arrow(ink))
  content((10.5, 1.95), anchor: "west", text(size: 5.5pt)[出来的路上做激活与池化])
  unit(draw, (8.0, 1.1), (12.8, 1.7), small[统一缓冲区])
  content((10.4, 0.7), text(size: 5.5pt)[留一半给双缓冲，一条指令最多流过 2048 行])
})
