// 9.2.3 图 4 FM-Index 反向精确区间收缩与带状仿射空位动态规划波前示意。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左侧面板 FM-Index 反向精确查找机理 (0 .. 6.75)
  rect((0, 0.10), (6.75, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.375, 6.12), anchor: "center", [*BWT 与 FM-Index 反向精确查找*])

  unit(draw, (0.25, 4.46), (6.50, 5.76),
    align(center)[#small[*离线压缩索引结构（人类参考仅占 2-4 GiB）*]\
      #tiny[循环移位按字典序排列取末列得 `BWT` 串\
        驻留累积频次小表 `C[c]` 与检查点秩表 `Occ(c, k)`]],
    bg: white, c: ink)

  unit(draw, (0.25, 3.22), (6.50, 4.18),
    align(center)[#tiny[*第 1 步（取末字符 `T`）*\ 后缀数组全区间 `[0, N)` 收缩至 `T` 起始段 `[C[T], N)`]],
    new: true)
  line((3.375, 3.22), (3.375, 2.90), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.25, 1.92), (6.50, 2.88),
    align(center)[#tiny[*第 2 步（向前读 `C`）*\ 更新 `low = C[C] + Occ(C, low)`，收缩至 `"CT"` 段]],
    new: true)
  line((3.375, 1.92), (3.375, 1.60), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.25, 0.34), (6.50, 1.58),
    align(center)[#tiny[*第 3 步（向前读 `G`）* 得 `"GCT"` 精确后缀区间 `[low, high)`\
      #text(fill: safe)[*总步数严格等于模式串长 $|P|$，与 32 亿参考总长无关*]]],
    bg: safe.lighten(91%), c: safe, w: 0.85pt)

  // 右侧面板 带状仿射空位动态规划与反斜线波前 (7.05 .. 14.00)
  rect((7.05, 0.10), (14.00, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.525, 6.12), anchor: "center", [*带状仿射动态规划（带宽 $2 w + 1$）与波前*])

  // 绘制 8x8 示意网格 (w = 2, 带宽 5)
  let gx = 7.42
  let gy = 2.42
  let cs = 0.39
  let ngrid = 8
  for r in range(ngrid) {
    for c in range(ngrid) {
      let x0 = gx + c * cs
      let y0 = gy + (ngrid - 1 - r) * cs
      let in_band = calc.abs(c - r) <= 2
      let on_path = (r == 0 and c == 0) or (r == 1 and c == 1) or (r == 2 and c == 2) or (r == 2 and c == 3) or (r == 2 and c == 4) or (r == 3 and c == 5) or (r == 4 and c == 5) or (r == 5 and c == 6) or (r == 6 and c == 7) or (r == 7 and c == 7)
      let cell_bg = if on_path and in_band { safe.lighten(70%) } else if in_band { accent.lighten(87%) } else { grey.lighten(15%) }
      let cell_st = if in_band { 0.6pt + accent } else { 0.45pt + ink.lighten(60%) }
      rect((x0, y0), (x0 + cs, y0 + cs), fill: cell_bg, stroke: cell_st)
    }
  }
  // 反斜线波前 r + c = 7 穿过带内单元 (r=5,c=2), (r=4,c=3), (r=3,c=4), (r=2,c=5)
  // 对应屏幕左下 (c=2, r=5 -> y = gy + 2*cs) 到右上 (c=6, r=2 -> y = gy + 6*cs)
  line((gx + 1.85 * cs, gy + 1.85 * cs), (gx + 6.15 * cs, gy + 6.15 * cs),
    stroke: (paint: warn, thickness: 1.25pt, dash: "dashed"))
  content((gx + 4.0 * cs, gy - 0.28), anchor: "center", tiny[灰色外角裁剪，红虚线为并行波前])

  unit(draw, (10.76, 4.08), (13.78, 5.66),
    align(center)[#small(text(fill: accent)[*带状裁剪 $O(w m)$*])\
      #tiny[净插入缺失不超过 $w$ 时，最优路径必落在 $|j - i| <= w$ 窄带内]],
    new: true)

  unit(draw, (10.76, 2.30), (13.78, 3.88),
    align(center)[#small(text(fill: warn)[*反斜线波前并行*])\
      #tiny[虚线 $i + j = k$ 上带内单元互不依赖，可单拍同步更新]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (7.30, 0.34), (13.78, 1.76),
    align(center)[#tiny[*Gotoh 仿射罚分* 维护匹配 $M$、插入 $I$、缺失 $D$ 三状态\
      长度 $l$ 连续空位罚分为 $o + l dot e_"ext"$（$o > e_"ext"$），贴合成段生物缺失规律]],
    bg: white, c: ink)
})
