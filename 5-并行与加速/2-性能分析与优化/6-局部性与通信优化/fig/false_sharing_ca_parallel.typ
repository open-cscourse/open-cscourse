// 5.2.6 多核 MESI 伪共享乒乓失效隔离与 1D/2D 避免通信划分及双缓冲重叠示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半图 [0, 6.68]: MESI 伪共享乒乓 vs 64B 对齐与私有累加
  let lw = 6.68
  rect((0, 0.10), (lw, 7.15), radius: 0.12, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((lw / 2, 6.80), anchor: "center",
    small(text(fill: warn)[*多核 MESI 伪共享乒乓与缓存行隔离*]))

  unit(draw, (0.30, 5.42), (2.88, 6.32),
    align(center)[#tiny[*核心 0 私有 L1* \ 写 `cnt[0]`（`M` 态）]],
    bg: warn.lighten(86%), c: warn, w: 0.75pt)
  unit(draw, (3.80, 5.42), (6.38, 6.32),
    align(center)[#tiny[*核心 1 私有 L1* \ 写 `cnt[1]`（置 `I` 态）]],
    bg: warn.lighten(86%), c: warn, w: 0.75pt)

  line((2.94, 5.98), (3.74, 5.98), stroke: 0.9pt + warn, mark: arrow(warn))
  line((3.74, 5.72), (2.94, 5.72), stroke: 0.9pt + warn, mark: arrow(warn))
  content((3.34, 6.26), anchor: "center", tiny(text(fill: warn)[RFO 失效]))

  unit(draw, (0.30, 3.60), (6.38, 5.18),
    align(center)[#tiny[*共处同一条 `64 B` 缓存行* \ `[cnt[0] | cnt[1] | ... | cnt[7]]` \ 两核改独立变量却争夺整条 `64 B` 行独占权 \ 触发跨核乒乓失效风暴，多核吞吐慢于单核]],
    bg: white, c: warn, w: 0.75pt)

  unit(draw, (0.30, 0.36), (6.38, 3.32),
    align(center)[#small(text(fill: okcol)[*根除伪共享与锁争用的工程方案*]) \ #v(3pt)
      #tiny[方案一为 `alignas(64)` 对齐，每线程独占 `64 B` 行 \ 方案二为线程私有寄存器累加，循环后一次写回 \ 方案三为分片锁与每线程本地缓冲，压低系数 $alpha, beta$]],
    bg: okcol.lighten(92%), c: okcol, w: 0.8pt)

  // 右半图 [7.00, 13.86]: 1D vs 2D 表面积-体积比通信降阶与双缓冲重叠
  let rx1 = 7.00
  let rx2 = 13.86
  let rw = rx2 - rx1
  rect((rx1, 0.10), (rx2, 7.15), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((rx1 + rw / 2, 6.80), anchor: "center",
    small(text(fill: accent)[*避免通信的并行划分与双缓冲流水线*]))

  let m1x = rx1 + 0.40
  let my = 4.55
  let ms = 1.60
  content((m1x + ms / 2, my + ms + 0.24), anchor: "center", tiny(text(fill: warn)[*1D 行块划分*]))
  for r in range(4) {
    let fc = if r == 1 { warn.lighten(66%) } else { white }
    rect((m1x, my + r * (ms / 4)), (m1x + ms, my + (r + 1) * (ms / 4)), fill: fc, stroke: 0.6pt + ink)
  }
  content((m1x + ms / 2, my - 0.44), anchor: "center",
    align(center, tiny[每核收全矩阵 $B$ \ 通信量 $Theta(N^2)$]))

  let m2x = rx1 + 2.52
  content((m2x + ms / 2, my + ms + 0.24), anchor: "center", tiny(text(fill: okcol)[*2D 棋盘划分*]))
  for r in range(4) {
    for c in range(4) {
      let fc = if (r == 2 and c == 1) { okcol.lighten(58%) } else if (r == 2 or c == 1) { okcol.lighten(86%) } else { white }
      rect((m2x + c * (ms / 4), my + r * (ms / 4)),
           (m2x + (c + 1) * (ms / 4), my + (r + 1) * (ms / 4)), fill: fc, stroke: 0.55pt + ink)
    }
  }
  content((m2x + ms / 2, my - 0.44), anchor: "center",
    align(center, tiny[仅沿行列广播 \ $Theta(N^2 \/ sqrt(P))$]))

  unit(draw, (rx1 + 4.48, my - 0.24), (rx2 - 0.24, my + ms + 0.12),
    align(center)[#tiny(text(fill: purple)[*2.5D 复制划分*]) \ #v(2pt)
      #tiny[持 $c$ 份副本 \ 再降 $sqrt(c)$ 倍 \ $Theta(N^2 \/ sqrt(c P))$]],
    bg: purple.lighten(91%), c: purple, w: 0.75pt)

  // 下半部: 非阻塞通信与双缓冲重叠时间线
  let tx = rx1 + 0.26
  let tw = rw - 0.52
  rect((tx, 0.36), (tx + tw, 3.50), radius: 0.10, fill: white, stroke: 0.75pt + accent)
  content((tx + tw / 2, 3.16), anchor: "center",
    tiny(text(fill: accent)[*双缓冲流水线重叠（步耗时压至 $max(T_"comp", T_"comm")$）*]))

  content((tx + 0.16, 2.48), anchor: "west", tiny[阻塞串行])
  unit(draw, (tx + 1.42, 2.24), (tx + 2.86, 2.72), tiny[算块 $k$], bg: okcol.lighten(82%), c: okcol, w: 0.65pt)
  unit(draw, (tx + 2.90, 2.24), (tx + 4.06, 2.72), tiny[收 $k+1$], bg: gold.lighten(82%), c: gold, w: 0.65pt)
  unit(draw, (tx + 4.10, 2.24), (tx + 5.54, 2.72), tiny[算 $k+1$], bg: okcol.lighten(82%), c: okcol, w: 0.65pt)

  content((tx + 0.16, 1.50), anchor: "west", tiny[计算流水])
  unit(draw, (tx + 1.42, 1.26), (tx + 2.86, 1.74), tiny[算缓冲 0], bg: okcol.lighten(78%), c: okcol, w: 0.65pt)
  unit(draw, (tx + 2.90, 1.26), (tx + 4.34, 1.74), tiny[算缓冲 1], bg: okcol.lighten(78%), c: okcol, w: 0.65pt)

  content((tx + 0.16, 0.80), anchor: "west", tiny[异步通信])
  unit(draw, (tx + 1.42, 0.56), (tx + 2.58, 1.04), tiny[收 $k+1$], bg: accent.lighten(82%), c: accent, w: 0.65pt)
  unit(draw, (tx + 2.90, 0.56), (tx + 4.06, 1.04), tiny[收 $k+2$], bg: accent.lighten(82%), c: accent, w: 0.65pt)
  content((tx + 4.48, 1.15), anchor: "west", tiny(text(fill: okcol)[*隐藏通信*]))
})
