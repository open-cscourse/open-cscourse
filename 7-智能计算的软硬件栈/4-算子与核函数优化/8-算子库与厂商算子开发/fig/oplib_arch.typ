// 7.4.8 工业级算子库三层解耦架构与外部临时工作区两阶段调度协议。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半区 算子库三层解耦架构 (0 .. 6.85)
  rect((0, 0.10), (6.85, 5.95), radius: 0.12, fill: grey.lighten(45%), stroke: 0.75pt + ink.lighten(35%))
  content((3.425, 5.62), anchor: "center", [*工业级算子库三层解耦架构*])

  unit(draw, (0.30, 4.02), (6.55, 5.28),
    align(center)[#text(fill: accent)[*第一层 对外契约接口与描述符层*] \
      #tiny[封装张量形状步长描述符、设备流句柄与状态契约 \ 典型代表含 cuBLAS、cuDNN 与昇腾 CANN aclnn]],
    new: true)

  line((3.425, 4.02), (3.425, 3.60), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.30, 2.15), (6.55, 3.58),
    align(center)[#text(fill: accent)[*第二层 启发式过滤与测速缓存层*] \
      #tiny[按对齐约束与工作区上限剪枝，实测选优后驻留缓存 \ 配合二进制持久化编译缓存与多后端插件动态加载]],
    new: true)

  line((3.425, 2.15), (3.425, 1.73), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.30, 0.32), (6.55, 1.71),
    align(center)[#text(fill: ink)[*第三层 参数化微内核模板与指令层*] \
      #tiny[将分块尺寸、精度与尾声融合参数化为微内核实例 \ 典型代表含 CUTLASS 模板库与跨芯片库 FlagGems]],
    bg: white)

  // 右半区 外部临时工作区两阶段无状态调用协议 (7.25 .. 14.20)
  rect((7.25, 0.10), (14.20, 5.95), radius: 0.12, fill: grey.lighten(45%), stroke: 0.75pt + ink.lighten(35%))
  content((10.725, 5.62), anchor: "center", [*临时工作区两阶段无状态调度协议*])

  unit(draw, (7.50, 4.28), (13.95, 5.28),
    align(center)[*上层调用方（深度学习框架执行器）* \
      #tiny[统一持有设备流与缓存显存池，禁止核函数私自申请]],
    bg: white)

  unit(draw, (7.50, 0.32), (13.95, 1.42),
    align(center)[#text(fill: accent)[*算子库调度器与选定微内核实例*] \
      #tiny[如 Split-K 矩阵乘需借用工作区暂存多份 FP32 部分和]],
    new: true)

  // 四步交互时序箭头（留足方框边距）
  let x1 = 8.40
  let x2 = 9.95
  let x4 = 12.95

  line((x1, 4.28), (x1, 1.45), stroke: 0.8pt + ink, mark: arrow(ink))
  unit(draw, (7.52, 2.52), (9.28, 3.40),
    tiny[*阶段一查询* \ 传张量描述符], bg: white, w: 0.65pt)

  line((x2, 1.45), (x2, 4.28), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (9.12, 1.62), (10.82, 2.48),
    tiny[#text(fill: accent)[*返回字节数*] \ 命中或实测选优], new: true, w: 0.65pt)

  unit(draw, (10.35, 3.30), (12.15, 4.12),
    tiny[#text(fill: ok_col)[*显存池借出*] \ 零同步切分空间], bg: ok_col.lighten(90%), c: ok_col, w: 0.65pt)

  line((x4, 4.28), (x4, 1.45), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  unit(draw, (11.95, 1.92), (13.95, 3.08),
    tiny[#text(fill: ok_col)[*阶段二执行*] \ 传数据与工作区 \ 算毕按流归还], bg: ok_col.lighten(90%), c: ok_col, w: 0.65pt)
})
