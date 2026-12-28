// 6.3.1 量化开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.10
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.14 cm

  unit(draw, (0, 5.08), (W, 6.04),
    align(center)[*问题起点（承接 2.1.2 数据格式表示与 6.2 大模型规模演进）*\
      #small[百亿级模型参数高度冗余且受限于片外显存访存带宽与能耗，亟需低比特离散表示压缩存储并加速计算]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.08), (bw / 2, 4.44), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、数学映射基石], [*线性量化与误差权衡*],
      [模型压缩四条路线总览 \ 对称与非对称仿射映射 \ 截断与舍入误差权衡]),
    (1 * (bw + gap), [二、尺度与编码扩展], [*量化粒度与低比特变体*],
      [张量、通道、词元与分组 \ 矩阵乘累加硬件兼容性 \ 码本、NF4 与微缩放浮点]),
    (2 * (bw + gap), [三、校准与微调机制], [*离线校准与伪量化训练*],
      [训练后极值与散度校准 \ 伪量化与直通估计器 \ 可学习步长与混合精度]),
    (3 * (bw + gap), [四、大模型前沿突破], [*激活离群值抑制算法*],
      [百倍激活尖峰崩塌机理 \ GPTQ 与 AWQ 权重量化 \ 通道平滑与哈达玛旋转]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.22), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.78), (x + bw, 3.96),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([细化\ 粒度], [参数\ 寻优], [抑制\ 尖峰])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.87), (x_to - 0.03, 2.87), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.78), (x_last, 1.16), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.47), anchor: "east", tiny[协同结构压缩与底层核函数])

  unit(draw, (0, 0.08), (W, 1.14),
    align(center)[*衔接 6.3.2 剪枝蒸馏与 7.4.4 低精度融合核函数*\
      #small[低比特量化与结构剪枝、知识蒸馏正交组合，并依托底层快速位解包与矩阵乘融合核函数兑现推理加速]],
    new: false, w: 0.85pt)
})
