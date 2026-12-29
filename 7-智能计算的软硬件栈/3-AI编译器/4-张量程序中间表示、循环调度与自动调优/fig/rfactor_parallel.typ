// 7.3.4 归约轴分解（rfactor）释放窄空间维长归约维算子的并行度
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板 窄空间维串行归约瓶颈
  box_node(draw, (0.0, 0.2), (7.6, 6.2), [], tone: "grey")
  content((3.8, 5.72), anchor: "center", small[解码阶段 GEMV（$M = 1$，长归约轴 $K$）])

  box_node(draw, (0.5, 3.65), (7.1, 5.15),
    small[空间轴过窄导致并行线程不足 \ 单线程串行遍历 `k = 0 .. K-1`],
    tone: "orange")
  line((3.8, 3.65), (3.8, 2.85), stroke: 0.85pt + c_orange, mark: arrow(c_orange))
  box_node(draw, (0.5, 0.65), (7.1, 2.85),
    small[单标量累加器 `C[0, j]` 写冲突 \ 多线程无法直接绑定归约轴 $k$ \ 大量计算核心处于闲置状态],
    tone: "grey", bg: white)

  // 中间变换箭头
  line((7.7, 3.2), (9.7, 3.2), stroke: 0.95pt + c_blue, mark: arrow(c_blue))
  content((8.7, 3.85), anchor: "center", small(text(fill: c_blue)[`split(k, 32)`]))
  content((8.7, 2.6), anchor: "center", small(text(fill: c_blue)[`rfactor`]))

  // 右面板 归约轴分解两阶段并行
  box_node(draw, (9.8, 0.2), (17.8, 6.2), [], tone: "blue")
  content((13.8, 5.72), anchor: "center", small(text(fill: c_blue)[`rfactor` 两阶段空间并行与短归约]))

  box_node(draw, (10.3, 3.55), (17.3, 5.15),
    small[第一阶段将 $k_i in [0, 32)$ 升格为空间轴 \ 32 条线程并发累加 `C_rf[k_i, j]`],
    tone: "blue", bg: white)
  line((13.8, 3.55), (13.8, 2.75), stroke: 0.9pt + c_green, mark: arrow(c_green))
  box_node(draw, (10.3, 0.65), (17.3, 2.75),
    small[第二阶段执行片上树状洗牌短归约 \ 汇总 32 个部分和写出 `C[0, j]` \ 无锁释放长归约维内部并行度],
    tone: "green")
})
