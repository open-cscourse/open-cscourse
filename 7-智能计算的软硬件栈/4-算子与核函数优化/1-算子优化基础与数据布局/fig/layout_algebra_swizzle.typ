// 7.4.1 层次化形状步长布局代数与共享内存异或 Swizzle 无冲突映射图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半框：层次化形状步长布局代数 (0 .. 6.72, y: 0 .. 5.90)
  rect((0, 0), (6.72, 5.90), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((3.36, 5.56), anchor: "center", small[*层次化形状与步长布局代数 $L = (S, D)$*])

  unit(draw, (0.24, 4.22), (6.48, 5.22),
    align(center)[#tiny[$4 times 8$ 矩阵按 $2 times 4$ 子块重组块间与块内坐标]\
      #small[$S = ((2, 2), (2, 4)), quad D = ((16, 4), (8, 1))$]],
    new: true, w: 0.85pt)

  let mx = 0.48
  let my = 3.38
  let cw = 0.72
  let ch = 0.50
  let tcols = (accent.lighten(86%), amber.lighten(87%), okcol.lighten(87%), purple.lighten(88%))
  let tbdr = (accent, amber, okcol, purple)

  for rt in range(2) {
    for ct in range(2) {
      let tid = rt * 2 + ct
      let bx0 = mx + ct * 4 * cw - 0.03
      let by1 = my - rt * 2 * ch + ch + 0.03
      let bx1 = mx + (ct + 1) * 4 * cw - 0.05
      let by0 = my - (rt + 1) * 2 * ch + ch + 0.05
      rect((bx0, by0), (bx1, by1), radius: 0.06, fill: none, stroke: 1.1pt + tbdr.at(tid))
      for ri in range(2) {
        for ci in range(4) {
          let r = rt * 2 + ri
          let c = ct * 4 + ci
          let addr = rt * 16 + ct * 4 + ri * 8 + ci * 1
          let x0 = mx + c * cw
          let y0 = my - r * ch
          unit(draw, (x0, y0), (x0 + cw - 0.08, y0 + ch - 0.08),
            micro[*#addr*], bg: tcols.at(tid), c: tbdr.at(tid), w: 0.65pt)
        }
      }
    }
  }

  unit(draw, (0.24, 0.20), (6.48, 1.56),
    align(center)[#tiny[坐标 $((1, 1), (0, 2))$ 对应右下紫块，由同构内积求值得]\
      #tiny[物理偏移 $1 times 16 + 1 times 4 + 0 times 8 + 2 times 1 = 22$]\
      #tiny[取零步长 $D_"Dev" = 0$ 可在同一代数下表达多卡复制]],
    bg: grey.lighten(55%), c: ink, w: 0.75pt)

  // 右半框：共享内存存储体冲突对比异或 Swizzle (6.98 .. 13.92)
  rect((6.98, 0), (13.92, 5.90), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((10.45, 5.56), anchor: "center", small[*共享内存异或交错（Swizzle）消除存储体冲突*])

  // 左小网格：朴素线性布局按列读第 0 列
  content((8.76, 5.08), anchor: "center", tiny(text(fill: warn)[*朴素行主序（4 行 $times$ 4 存储体）*]))
  let gx1 = 7.50
  let gy = 4.22
  let sw = 0.64
  let sh = 0.50
  rect((gx1 - 0.04, gy - 3 * sh - 0.04), (gx1 + sw - 0.02, gy + sh - 0.02), radius: 0.05, fill: warn.lighten(88%), stroke: 1.1pt + warn)
  for r in range(4) {
    for c in range(4) {
      let b = c
      let is_c0 = (c == 0)
      unit(draw, (gx1 + c * sw, gy - r * sh), (gx1 + (c + 1) * sw - 0.06, gy - r * sh + sh - 0.06),
        micro[#if is_c0 { text(fill: warn)[*B#b*] } else { [B#b] }],
        bg: if is_c0 { warn.lighten(84%) } else { white },
        c: if is_c0 { warn } else { ink.lighten(35%) }, w: 0.7pt)
    }
  }
  content((8.76, 2.22), anchor: "center", align(center, tiny(text(fill: warn)[按列读逻辑第 0 列时\ 4 条线程同撞 *B0*（4 路冲突）])))

  // 右小网格：异或 Swizzle (phys_col = col ^ row)
  content((12.18, 5.08), anchor: "center", tiny(text(fill: okcol)[*异或交错 `phys = col ^ row`*]))
  let gx2 = 10.92
  for r in range(4) {
    for c in range(4) {
      let phys_b = c.bit-xor(r)
      let is_logic_c0 = (phys_b == r)
      unit(draw, (gx2 + phys_b * sw, gy - r * sh), (gx2 + (phys_b + 1) * sw - 0.06, gy - r * sh + sh - 0.06),
        micro[#if is_logic_c0 { text(fill: okcol)[*B#phys_b*] } else { [B#phys_b] }],
        bg: if is_logic_c0 { okcol.lighten(84%) } else { white },
        c: if is_logic_c0 { okcol } else { ink.lighten(35%) }, w: 0.7pt)
    }
  }
  content((12.18, 2.22), anchor: "center", align(center, tiny(text(fill: okcol)[逻辑第 0 列沿对角散落\ 分命中 *B0..B3*（1 路零冲突）])))

  unit(draw, (7.22, 0.20), (13.68, 1.66),
    align(center)[#tiny[$"Swizzle"_(B, M, S)(a) = a xor ((a >> S) op("&") ((2^B - 1) << M))$]\
      #tiny[保持低 $M$ 位连续，不破坏 128 位向量加载对齐]\
      #tiny[零填充且满足对合双射，按行写与按列读双向零冲突]],
    bg: accent.lighten(92%), c: accent, w: 0.8pt)
})
