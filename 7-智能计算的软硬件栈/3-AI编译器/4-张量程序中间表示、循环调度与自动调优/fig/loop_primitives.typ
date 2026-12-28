// 7.3.4 循环分块重排（split 与 reorder）及计算位置内联（compute_at 与 inline）机理对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左面板 (a) split 与 reorder
  unit(draw, (0, 0.15), (6.90, 5.45), [], bg: grey.lighten(55%), c: ink, w: 0.75pt)
  content((3.45, 5.10), anchor: "center", [*（a）`split` 与 `reorder` 构造二维分块局部访存*])

  // 左小格 4x4 朴素扫描
  content((1.62, 4.52), anchor: "center", tiny[*朴素双层循环行优先扫描*])
  let gx0 = 0.52
  let gy0 = 1.92
  let cs = 0.55
  for r in range(4) {
    for c in range(4) {
      let x = gx0 + c * cs
      let y = gy0 + (3 - r) * cs
      rect((x, y), (x + cs - 0.05, y + cs - 0.05), radius: 0.04, fill: white, stroke: 0.65pt + ink)
    }
    let ym = gy0 + (3 - r) * cs + (cs - 0.05) / 2
    line((gx0 + 0.10, ym), (gx0 + 4 * cs - 0.18, ym), stroke: 0.8pt + warn, mark: arrow(warn))
  }
  unit(draw, (0.20, 0.38), (3.18, 1.58),
    align(center)[#tiny[长步长跨列扫过右矩阵 \ 缓存行频繁失效被挤出 \ 片外显存重复读取严重]],
    bg: warn.lighten(92%), c: warn, w: 0.7pt)

  // 中间箭头
  line((2.98, 3.00), (3.86, 3.00), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.42, 3.50), anchor: "center", align(center, tiny(text(fill: accent)[`split(2)`\ `reorder`])))

  // 右小格 4x4 切分为 2x2 分块
  content((5.25, 4.52), anchor: "center", tiny(text(fill: accent)[*二维分块驻留片上扫描*]))
  let tx0 = 4.10
  let cols_bg = (accent.lighten(82%), accent.lighten(91%), okc.lighten(86%), grey.lighten(20%))
  for tr in range(2) {
    for tc in range(2) {
      let tid = tr * 2 + tc
      let bx = tx0 + tc * (2 * cs + 0.12)
      let by = gy0 + (1 - tr) * (2 * cs + 0.12) - 0.12
      rect((bx - 0.04, by - 0.04), (bx + 2 * cs - 0.01, by + 2 * cs - 0.01),
        radius: 0.06, fill: cols_bg.at(tid), stroke: 0.85pt + accent)
      for r in range(2) {
        for c in range(2) {
          let x = bx + c * cs
          let y = by + (1 - r) * cs
          rect((x, y), (x + cs - 0.06, y + cs - 0.06), radius: 0.03, fill: white, stroke: 0.55pt + ink)
        }
      }
      let cx = bx + cs - 0.03
      let cy = by + cs - 0.03
      rect((cx - 0.30, cy - 0.16), (cx + 0.30, cy + 0.16), radius: 0.05, fill: white, stroke: 0.5pt + accent)
      content((cx, cy), anchor: "center", tiny(text(fill: accent)[*块#(tid + 1)*]))
    }
  }
  unit(draw, (3.72, 0.38), (6.70, 1.58),
    align(center)[#tiny[逐块算完 $B_M times B_N$ 子块 \ 输入小块常驻高速缓存 \ 算术强度随块宽线性提升]],
    new: true, w: 0.75pt)

  // 右面板 (b) compute_at 与 compute_inline
  unit(draw, (7.30, 0.15), (W, 5.45), [], bg: grey.lighten(55%), c: ink, w: 0.75pt)
  content((10.75, 5.10), anchor: "center", [*（b）`compute_at` 与 `compute_inline` 消除片外缓冲*])

  // 上半部 未移动计算位置
  content((10.75, 4.54), anchor: "center", tiny[*默认独立循环（全尺寸中间张量落地片外显存）*])
  unit(draw, (7.52, 3.30), (9.42, 4.25),
    align(center)[#tiny[*生产者循环*\ 算出整张 $C$]], bg: white, c: ink, w: 0.75pt)
  line((9.42, 3.77), (9.78, 3.77), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (9.78, 3.30), (11.72, 4.25),
    align(center)[#tiny[*片外全局显存*\ `C[M, N]` 整表]], bg: warn.lighten(90%), c: warn, w: 0.8pt)
  line((11.72, 3.77), (12.08, 3.77), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (12.08, 3.30), (13.98, 4.25),
    align(center)[#tiny[*消费者循环*\ 重读 $C$ 算激活]], bg: white, c: ink, w: 0.75pt)

  line((10.75, 3.22), (10.75, 2.72), stroke: 0.85pt + accent, mark: arrow(accent))
  content((12.35, 2.97), anchor: "center", tiny(text(fill: accent)[移入分块循环并逐点内联]))

  // 下半部 融合入分块循环内
  unit(draw, (7.52, 0.38), (13.98, 2.64), [], bg: accent.lighten(93%), c: accent, w: 0.85pt)
  content((10.75, 2.34), anchor: "center", tiny(text(fill: accent)[*消费者外层分块循环 `for io, jo` 作用域内部*]))

  unit(draw, (7.70, 0.62), (9.58, 1.98),
    align(center)[#tiny[*`compute_at`*\ 按需算出当前\ $B_M times B_N$ 子块]], bg: white, c: accent, w: 0.75pt)
  line((9.58, 1.30), (9.88, 1.30), stroke: 0.8pt + okc, mark: arrow(okc))
  unit(draw, (9.88, 0.62), (11.76, 1.98),
    align(center)[#tiny[*片上微小缓冲*\ `C_tile` 驻留\ 零片外显存写回]], bg: okc.lighten(90%), c: okc, w: 0.8pt)
  line((11.76, 1.30), (12.06, 1.30), stroke: 0.8pt + okc, mark: arrow(okc))
  unit(draw, (12.06, 0.62), (13.82, 1.98),
    align(center)[#tiny[*算子内联展开*\ 偏置与激活公式\ 原地代换写回 $Y$]], bg: white, c: accent, w: 0.75pt)
})
