#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  content((3.8, 7.05), title-txt[常驻持久化巨型核函数])
  rect((0.0, 0.0), (7.6, 6.65), radius: 0.15, fill: gray-f, stroke: 0.8pt + gray-s)

  rbox(draw, (0.40, 5.05), (7.20, 6.25), [逐算子发射受阻于全局屏障\ #small[尾块空泡与激活反复落地]], fill: bad-bg, stroke: bad)

  rect((0.40, 0.40), (7.20, 4.65), radius: 0.12, fill: green-f, stroke: 0.9pt + green-s)
  content((3.8, 4.25), small[单一常驻巨核（按 SM 数启动）])
  rbox(draw, (0.70, 2.70), (3.65, 3.85), small[投影分块\ 写二级缓存], fill: white, stroke: blue-s)
  rbox(draw, (3.95, 2.70), (6.90, 3.85), small[注意力块\ 原子触发], fill: blue-f, stroke: blue-s)
  line((3.65, 3.28), (3.95, 3.28), stroke: 0.85pt + green-s, mark: arr(green-s))
  rbox(draw, (0.65, 0.75), (6.95, 2.25), [计算与对称显存通信重叠\ #small[消除中途发射与屏障等待]], fill: orange-f, stroke: orange-s)

  content((12.4, 7.05), title-txt[Mirage 三层图超优化])
  rect((8.4, 0.0), (16.4, 6.65), radius: 0.15, fill: gray-f, stroke: 0.8pt + blue-s)

  rbox(draw, (8.80, 5.15), (16.00, 6.25), [内核级图划定 HBM 跨算子融合边界], fill: blue-f, stroke: blue-s)
  line((12.4, 5.15), (12.4, 4.65), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  rbox(draw, (8.80, 3.55), (16.00, 4.65), [线程块级图定义 SRAM 循环与累加], fill: green-f, stroke: green-s)
  line((12.4, 3.55), (12.4, 3.05), stroke: 0.85pt + green-s, mark: arr(green-s))
  rbox(draw, (8.80, 1.95), (16.00, 3.05), [线程级图执行寄存器代数延迟缩放], fill: white, stroke: green-s)
  line((12.4, 1.95), (12.4, 1.45), stroke: 0.85pt + orange-s, mark: arr(orange-s))
  rbox(draw, (8.80, 0.40), (16.00, 1.45), [有限域 $ZZ_p$ 随机指纹微秒级校验], fill: orange-f, stroke: orange-s)
})
