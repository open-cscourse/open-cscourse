// 7.4.3 端侧零拷贝指针表间接卷积（Indirect Convolution）寻址架构。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：原地 NHWC 输入与单份共享零向量
  rect((0, 0), (5.20, 5.55), radius: 0.14, fill: slt_bg, stroke: 0.8pt + slt_s)
  content((2.60, 5.10), anchor: "center", small[*原地 NHWC 输入与零向量*])

  unit(draw, (0.35, 3.70), (4.85, 4.55),
    tiny[像素 $(0, 0)$ 连续 $C_"in"$ 通道],
    bg: white, c: slt_s, w: 0.75pt)

  unit(draw, (0.35, 2.68), (4.85, 3.53),
    tiny[像素 $(0, 1)$ 连续 $C_"in"$ 通道],
    bg: white, c: slt_s, w: 0.75pt)

  unit(draw, (0.35, 1.66), (4.85, 2.51),
    tiny[像素 $(h, w)$ 原地零复制],
    bg: white, c: slt_s, w: 0.75pt)

  unit(draw, (0.35, 0.42), (4.85, 1.44),
    tiny[*共享零向量* `zero_vec` \ 全局单份，长度 $C_"in"$],
    bg: org_bg, c: org_s, w: 0.8pt)

  // 中栏：轻量指针间接查找表
  rect((5.85, 0), (11.65, 5.55), radius: 0.14, fill: slt_bg, stroke: 0.85pt + blue_s)
  content((8.75, 5.10), anchor: "center", small(text(fill: blue_s)[*轻量指针间接查找表*]))

  unit(draw, (6.20, 3.58), (11.30, 4.55),
    tiny[越界偏移 $->$ 指向 `zero_vec`],
    bg: org_bg, c: org_s, w: 0.75pt)

  unit(draw, (6.20, 2.40), (11.30, 3.37),
    tiny[合法偏移 $->$ 指向像素基址],
    bg: blue_bg, c: blue_s, w: 0.75pt)

  unit(draw, (6.20, 0.42), (11.30, 2.15),
    tiny[共 $(N H_"out" W_"out") times (K_H K_W)$ 项 \ 体积缩小 $C_"in"$ 倍，跨帧免重建],
    bg: white, c: blue_s, w: 0.75pt)

  // 指针引用箭头
  line((6.20, 4.06), (4.90, 0.93), stroke: (paint: org_s, thickness: 0.8pt, dash: "dashed"), mark: arrow(org_s))
  line((6.20, 2.88), (4.90, 4.12), stroke: 0.85pt + blue_s, mark: arrow(blue_s))

  // 右栏：无分支流式微内核
  rect((12.30, 0), (17.50, 5.55), radius: 0.14, fill: slt_bg, stroke: 0.85pt + grn_s)
  content((14.90, 5.10), anchor: "center", small(text(fill: grn_s)[*无分支寄存器微内核*]))

  line((11.70, 2.95), (12.25, 2.95), stroke: 0.85pt + blue_s, mark: arrow(blue_s))

  unit(draw, (12.65, 2.60), (17.15, 4.55),
    tiny[*顺序解引用流式内积* \ 沿 `ptr[0..Cin-1]` 向量加载 \ 省去越界分支与地址乘加],
    bg: grn_bg, c: grn_s, w: 0.8pt)

  unit(draw, (12.65, 0.42), (17.15, 2.25),
    tiny[*单一微内核通用* \ 兼容任意步幅与膨胀 \ 避免特化汇编膨胀],
    bg: white, c: grn_s, w: 0.8pt)
})
