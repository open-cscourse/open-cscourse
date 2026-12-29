// 7.3.1 离线静态整图交换路线对比平坦零拷贝加原位动静融合即时编译路线
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 上泳道：离线静态整图交换路线
  rect((0, 4.1), (17.6, 7.3), radius: 0.16, fill: grey_f, stroke: 0.85pt + grey_s)
  content((8.8, 6.8), anchor: "center", small[*离线静态整图交换路线（ONNX 标准算子集与 TLV 流解析）*])

  box_node(draw, (0.4, 4.45), (5.6, 6.25),
    small[*离线导出单图*\ 拆解为固定 `Opset`],
    fill_c: white, stroke_c: grey_s)
  line((5.6, 5.35), (6.2, 5.35), stroke: 0.85pt + grey_s, mark: arrow(grey_s))

  box_node(draw, (6.2, 4.45), (11.4, 6.25),
    small[*顺序字节流解包*\ 堆分配与张量拷贝],
    fill_c: white, stroke_c: grey_s)
  line((11.4, 5.35), (12.0, 5.35), stroke: 0.85pt + orange_s, mark: arrow(orange_s))

  box_node(draw, (12.0, 4.45), (17.2, 6.25),
    small(text(fill: orange_s)[*大模型场景受限*\ 难固化动态 KV 与通信]),
    fill_c: orange_f, stroke_c: orange_s)

  // 下泳道：平坦零拷贝与原位动静融合编译路线
  rect((0, 0), (17.6, 3.6), radius: 0.16, fill: grey_f, stroke: 0.95pt + blue_s)
  content((8.8, 3.1), anchor: "center", small(text(fill: blue_s)[*原位动静融合编译路线（平坦零拷贝权重协同 `torch.compile`）*]))

  box_node(draw, (0.4, 0.4), (5.7, 2.45),
    small(text(fill: green_s)[*平坦格式 `safetensors`*\ 偏移表配 `mmap`\ $O(1)$ 零拷贝直读]),
    fill_c: green_f, stroke_c: green_s)
  line((5.7, 1.425), (6.3, 1.425), stroke: 0.85pt + blue_s, mark: arrow(blue_s))

  box_node(draw, (6.3, 0.4), (11.5, 2.45),
    small(text(fill: blue_s)[*宿主动态编排*\ Python 连续批处理\ 捕获符号形状子图]),
    fill_c: blue_f, stroke_c: blue_s)
  line((11.5, 1.425), (12.1, 1.425), stroke: 0.85pt + blue_s, mark: arrow(blue_s))

  box_node(draw, (12.1, 0.4), (17.2, 2.45),
    small(text(fill: blue_s)[*多层 IR 即时编译*\ 生成融合核函数\ 协同手写库与通信]),
    fill_c: blue_f, stroke_c: blue_s)
})
