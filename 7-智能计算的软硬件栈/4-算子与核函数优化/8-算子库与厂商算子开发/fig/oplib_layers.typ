// 7.4.8 工业级算子库三层解耦与多后端动态插件架构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧三层解耦架构 (x: 0 .. 11.4)
  rect((0, 0.0), (11.4, 7.2), radius: 0.16, fill: bg_grey, stroke: 0.8pt + c_grey)
  content((5.7, 6.75), anchor: "center", text(fill: ink, weight: "medium")[算子库三层解耦架构])

  box_node(draw, (0.45, 4.70), (10.95, 6.30),
    [
      #text(fill: c_blue, weight: "medium")[对外契约接口与描述符层] \
      #small[记录形状、步长、精度与融合属性（cuBLAS / cuDNN / aclnn）]
    ],
    tone: "blue")

  line((5.7, 4.70), (5.7, 4.18), stroke: 0.9pt + c_blue, mark: arrow(c_blue))

  box_node(draw, (0.45, 2.50), (10.95, 4.15),
    [
      #text(fill: c_orange, weight: "medium")[启发式剪枝与测速缓存层] \
      #small[过滤对齐与工作区上限，结合形状测速缓存与磁盘编译缓存]
    ],
    tone: "orange")

  line((5.7, 2.50), (5.7, 1.98), stroke: 0.9pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (0.45, 0.35), (10.95, 1.95),
    [
      #text(fill: c_green, weight: "medium")[参数化微内核模板与指令层] \
      #small[编译期实例化分块与尾声融合（CUTLASS / Catlass / FlagGems）]
    ],
    tone: "green")

  // 右侧动态后端插件挂载 (x: 12.3 .. 18.0)
  rect((12.3, 0.0), (18.0, 7.2), radius: 0.16, fill: bg_grey, stroke: 0.8pt + c_grey)
  content((15.15, 6.75), anchor: "center", text(fill: ink, weight: "medium")[多后端插件解耦])

  box_node(draw, (12.7, 4.45), (17.6, 6.15),
    [
      #text(fill: c_grey, weight: "medium")[框架设备抽象层] \
      #small[`PrivateUse1` 扩展钩子]
    ],
    tone: "grey", bg: white)

  line((15.15, 4.45), (15.15, 3.60), stroke: 0.9pt + c_blue, mark: arrow(c_blue))
  content((15.35, 4.02), anchor: "west", tiny[动态加载])

  box_node(draw, (12.7, 1.45), (17.6, 3.55),
    [
      #text(fill: c_blue, weight: "medium")[厂商共享库插件] \
      #small[挂载缓存显存池、设备流 \ 与算子绑定（如 `torch_npu`）]
    ],
    tone: "blue")

  line((12.7, 2.50), (11.42, 3.32), stroke: 0.9pt + c_blue, mark: arrow(c_blue))
})
