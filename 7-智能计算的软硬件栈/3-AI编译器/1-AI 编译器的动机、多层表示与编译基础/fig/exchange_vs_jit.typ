// 7.3.1 离线静态整图交换路线与大模型动静融合即时编译路线对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 上半部分：离线静态整图交换路线
  rect((0, 3.20), (W, 6.08), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(30%))
  content((W / 2, 5.75), anchor: "center", small[*路线甲 离线静态整图导出与跨框架交换路线（ONNX / FlatBuffers）*])

  unit(draw, (0.24, 3.98), (2.80, 5.30),
    tiny[*训练框架模型*\ PyTorch / TF\ 离线追踪导出], bg: white, c: ink, w: 0.75pt)
  line((2.80, 4.64), (3.24, 4.64), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (3.24, 3.98), (6.54, 5.30),
    tiny[*标准算子集文件*\ 固定 `Opset` 算子图\ 树式或偏移表零拷贝], bg: white, c: ink, w: 0.75pt)
  line((6.54, 4.64), (6.98, 4.64), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (6.98, 3.98), (9.90, 5.30),
    tiny[*独立推理引擎*\ ONNX Runtime\ TensorRT / 端侧核], bg: white, c: ink, w: 0.75pt)

  unit(draw, (10.18, 3.44), (13.96, 5.35),
    align(center)[#tiny(text(fill: warn)[*大模型场景受限根因*])\
      #v(2pt) #tiny[定制算子落后标准集\ 自回归分页 KV 缓存与\ 跨卡通信难固化为单图]],
    bg: warn.lighten(92%), c: warn, w: 0.75pt)

  content((5.08, 3.56), anchor: "center", tiny[适用场景 拓扑固定的视觉语音模型、无 Python 环境的端侧与嵌入式部署])

  // 下半部分：现代动静融合即时编译路线
  rect((0, 0.05), (W, 2.94), radius: 0.12, fill: accent.lighten(96%), stroke: 0.85pt + accent)
  content((W / 2, 2.61), anchor: "center", small(text(fill: accent)[*路线乙 大模型动静融合即时编译路线（`torch.compile` 协同多层 IR 与平坦权重）*]))

  unit(draw, (0.24, 0.78), (3.34, 2.16),
    tiny[*动态宿主编排层*\ Python 连续批处理\ 分页 KV 缓存表管理], bg: white, c: ink, w: 0.75pt)
  line((3.34, 1.47), (3.76, 1.47), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (3.76, 0.78), (6.94, 2.16),
    tiny[*局部图捕获与权重*\ 捕获符号形状子图\ 平坦格式零拷贝映射], new: true, w: 0.8pt)
  line((6.94, 1.47), (7.36, 1.47), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.36, 0.78), (10.66, 2.16),
    tiny[*多层 IR 与块级编译*\ 图级融合与内存规划\ 生成 Triton 融合核], new: true, w: 0.85pt)
  line((10.66, 1.47), (11.08, 1.47), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (11.08, 0.78), (13.96, 2.16),
    tiny[*异构协同执行*\ 自编译融合核函数\ 协同手写库与通信], bg: white, c: ink, w: 0.75pt)

  content((W / 2, 0.38), anchor: "center", tiny(text(fill: accent)[核心优势 保留动态推理服务系统调度灵活性，同时对计算与访存热点子图实施原位跨层编译加速]))
})
