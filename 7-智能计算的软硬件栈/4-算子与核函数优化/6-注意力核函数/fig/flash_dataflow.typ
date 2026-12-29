#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧标题（置于外框上方，不压框线）
  content((3.7, 7.35), title-txt[标准三步注意力（片外落地二次方矩阵）])
  rect((0.0, 0.0), (7.4, 6.95), radius: 0.15, fill: gray-f, stroke: 0.8pt + gray-s)

  rbox(draw, (0.45, 5.45), (6.95, 6.60), [片外 HBM 输入 $Q, K, V$（各 $N times d$）], fill: blue-f, stroke: blue-s)
  line((3.7, 5.45), (3.7, 4.75), stroke: 0.9pt + bad, mark: arr(bad))
  rbox(draw, (0.45, 2.95), (6.95, 4.75), [片外 HBM 显式实例化 $S, P in RR^(N times N)$\ #small[单头 $N=32768$ 占 2 GiB，往返读写 $4 N^2$]], fill: bad-bg, stroke: bad)
  line((3.7, 2.95), (3.7, 2.25), stroke: 0.9pt + bad, mark: arr(bad))
  rbox(draw, (0.45, 0.45), (6.95, 2.25), [三次独立核函数反复等待显存总线\ #small[空间复杂度 $O(N^2)$，带宽受限]], fill: white, stroke: bad)

  // 右侧标题
  content((12.3, 7.35), title-txt[FlashAttention（片上流式分块重缩放）])
  rect((8.2, 0.0), (16.4, 6.95), radius: 0.15, fill: gray-f, stroke: 0.8pt + green-s)

  rbox(draw, (8.65, 5.45), (15.95, 6.60), [片外 HBM 流式读取键值块 $K_j, V_j$（$B_c times d$）], fill: blue-f, stroke: blue-s)
  line((12.3, 5.45), (12.3, 4.80), stroke: 0.9pt + green-s, mark: arr(green-s))

  rect((8.65, 2.25), (15.95, 4.80), radius: 0.12, fill: green-f, stroke: 0.9pt + green-s)
  content((12.3, 4.42), small[片上高速 SRAM 与寄存器常驻状态])
  rbox(draw, (8.95, 2.55), (11.95, 4.00), [查询块 $Q_i$\ #small[$B_r times d$ 仅读一次]], fill: white, stroke: blue-s)
  rbox(draw, (12.25, 2.55), (15.65, 4.00), [在线更新 $(m_i, ell_i)$\ #small[重缩放累加 $O_i$]], fill: orange-f, stroke: orange-s)

  line((12.3, 2.25), (12.3, 1.65), stroke: 0.9pt + green-s, mark: arr(green-s))
  rbox(draw, (8.65, 0.45), (15.95, 1.65), [尾声除以 $ell_i$ 一次性写回 $O_i$，访存 $Theta(N^2 d^2 / M)$], fill: blue-f, stroke: green-s)
})
