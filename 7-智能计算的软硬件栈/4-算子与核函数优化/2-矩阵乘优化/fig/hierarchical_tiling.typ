// 图 3：GPU 线程块共享内存分块嵌套线程二维外积寄存器分块的数据通路。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左：片外高带宽显存
  card(draw, (0.0, 1.40), (4.35, 6.20),
    [*片外高带宽显存*\
     输入 $A$ ($M times K$)\
     输入 $B$ ($K times N$)\
     $64^3$ 朴素读 $524288$ 次],
    bg: gray_f, stroke_c: gray_s)

  line((4.35, 3.80), (5.85, 3.80), stroke: 1.0pt + blue_s, mark: arrow(blue_s))
  content((5.10, 4.45), anchor: "center", small[$128$ 位\ 合并读])

  // 中：线程块共享内存分块
  card(draw, (5.85, 1.40), (11.15, 6.20),
    [
      #text(weight: "bold", fill: blue_s)[线程块共享内存分块]\
      装填 $B_M times B_K$ 与 $B_K times B_N$\
      异或换址消除 $32$ 体冲突\
      显存读降至 $16384$（省 $32$ 倍）
    ],
    bg: blue_f, stroke_c: blue_s)

  line((11.15, 3.80), (12.65, 3.80), stroke: 1.0pt + green_s, mark: arrow(green_s))
  content((11.90, 4.45), anchor: "center", small[片段\ 装载])

  // 右：线程私有寄存器微块
  card(draw, (12.65, 1.40), (17.55, 6.20),
    [
      #text(weight: "bold", fill: green_s)[私有寄存器外积微块]\
      常驻 $T_M times T_N$ 累加器\
      每步读 $T_M + T_N$ 边缘向量\
      片上读 $131072$（再省 $4$ 倍）
    ],
    bg: green_f, stroke_c: green_s)

  // 底部尾声融合回写通路
  card(draw, (2.60, 0.0), (14.95, 1.00),
    small[归约毕原地执行偏置激活尾声融合，经共享内存连续对齐刷回输出 $C$],
    bg: orange_f, stroke_c: orange_s)

  line((15.40, 1.40), (15.40, 0.50), (14.95, 0.50), stroke: 0.9pt + orange_s, mark: arrow(orange_s))
  line((2.60, 0.50), (2.18, 0.50), (2.18, 1.40), stroke: 0.9pt + orange_s, mark: arrow(orange_s))
})
