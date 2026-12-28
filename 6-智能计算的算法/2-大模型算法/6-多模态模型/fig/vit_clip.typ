// 6.2.6 ViT 图像分块词元化与 CLIP 双塔图文相似度对比矩阵图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半框 (0..6.85) ViT 图像分块词元化
  rect((0, 0.10), (6.85, 5.75), radius: 0.12, stroke: 0.7pt + ink.lighten(45%), fill: grey.lighten(60%))
  content((3.42, 5.46), anchor: "center", small(text(fill: accent)[*（a）ViT 图像无重叠分块与词元序列编码*]))

  // 3x3 图像分块示意 (0.42..1.92, 3.38..4.88)
  let gx = 0.45
  let gy = 3.40
  let cs = 0.50
  for r in range(3) {
    for c in range(3) {
      let idx = (2 - r) * 3 + c + 1
      rect((gx + c * cs, gy + r * cs), (gx + (c + 1) * cs - 0.04, gy + (r + 1) * cs - 0.04),
        radius: 0.04, fill: accent.lighten(82%), stroke: 0.65pt + accent)
      content((gx + (c + 0.5) * cs - 0.02, gy + (r + 0.5) * cs - 0.02), anchor: "center", tiny[$x_#idx$])
    }
  }
  content((gx + 1.5 * cs, gy - 0.24), anchor: "center", tiny[图像 $H times W times C$])

  line((2.02, 4.14), (2.82, 4.14), stroke: 0.8pt + accent, mark: arrow(accent))
  content((2.42, 4.44), anchor: "center", tiny[展平投影])

  // 线性投影与位置编码框 (宽 3.72 cm, 高 1.42 cm)
  unit(draw, (2.88, 3.42), (6.60, 4.86),
    align(center)[*线性块嵌入 $E$*\
      #tiny[拼接 `[CLS]` 加位置编码]\
      #tiny[序列 $z_0 in RR^((N+1) times d)$]],
    new: true)

  line((4.74, 3.42), (4.74, 2.86), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (0.35, 1.66), (6.60, 2.84),
    align(center)[*$L$ 层标准 Transformer 编码器*\
      #tiny[首层即具备跨全图所有分块的全局自注意力感受野]],
    bg: white)

  line((3.48, 1.66), (3.48, 1.16), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.35, 0.30), (6.60, 1.14),
    align(center)[#tiny[池化投影并 $L_2$ 归一化输出图像单位向量 $hat(u)_i in RR^(d_e)$]],
    bg: okcol.lighten(90%), c: okcol)

  // 右半框 (7.15..14.20) CLIP 双塔相似度矩阵
  rect((7.15, 0.10), (14.20, 5.75), radius: 0.12, stroke: 0.7pt + ink.lighten(45%), fill: grey.lighten(60%))
  content((10.67, 5.46), anchor: "center", small(text(fill: accent)[*（b）CLIP 双塔图文余弦相似度对比矩阵*]))

  // 顶部文本塔示意
  unit(draw, (8.80, 4.48), (13.95, 5.14),
    align(center)[#tiny[*文本编码器* 输出单位向量 $hat(v)_1, hat(v)_2, hat(v)_3, hat(v)_4$]],
    new: true)

  // 左侧图像塔标签
  unit(draw, (7.36, 1.88), (8.68, 4.22),
    align(center)[#tiny[*图像塔*\ 批向量\ $hat(u)_1$\ $hat(u)_2$\ $hat(u)_3$\ $hat(u)_4$]],
    bg: okcol.lighten(90%), c: okcol)

  // 4x4 相似度矩阵 (8.95..13.75, 1.88..4.28)
  let mx = 8.95
  let my = 1.88
  let mw = 1.22
  let mh = 0.58
  for r in range(4) {
    let i = r + 1
    for c in range(4) {
      let j = c + 1
      let y0 = my + (3 - r) * mh
      let x0 = mx + c * mw
      let is_diag = (i == j)
      rect((x0, y0), (x0 + mw - 0.06, y0 + mh - 0.05),
        radius: 0.05,
        fill: if is_diag { accent.lighten(78%) } else { white },
        stroke: if is_diag { 0.9pt + accent } else { 0.55pt + ink.lighten(40%) })
      content((x0 + (mw - 0.06) / 2, y0 + (mh - 0.05) / 2), anchor: "center",
        tiny(if is_diag { text(fill: accent)[*$S_(#i #j)$ 正*] } else { text(fill: ink.lighten(30%))[$S_(#i #j)$] }))
    }
  }

  // 底部对比说明框
  unit(draw, (7.36, 0.30), (13.98, 1.62),
    align(center)[#tiny[$S_(i j) = (hat(u)_i^top hat(v)_j) / tau$，主对角线 $B$ 项为配对图文正样本]\
      #tiny[*CLIP* 沿行与列双向做全局 Softmax 对称交叉熵]\
      #tiny[*SigLIP* 改为 $B^2$ 项独立二元对数损失，免除跨卡同步]],
    bg: white)
})
