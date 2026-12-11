// 第 2 步：三块便笺换成统一缓冲区、累加器与权重队列之后，这台机器的结构。蓝色是这一步
// 新加入的部分。容量与边长取自 Jouppi 等，ISCA 2017，第 2 节：256×256 的八位乘加阵列、
// 24 MiB 统一缓冲区、4 MiB 的 32 位累加器、四级深的权重队列、8 GiB 权重存储、28 纳米、700 MHz。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  unit(draw, (0, 2.6), (1.6, 3.8), [主机内存\ 经 PCIe])
  unit(draw, (0, 0.4), (1.6, 1.6), [片外权重\ 存储 8 GiB])
  unit(draw, (2.6, 2.4), (5.2, 4.0), [统一缓冲区 24 MiB\ 存上一层的输出\ 与下一层的输入],
    new: true)
  unit(draw, (2.6, 0.5), (5.2, 1.5), [权重队列，四级深], new: true)
  unit(draw, (6.6, 1.4), (8.8, 3.2), [矩阵乘单元\ 256×256])
  unit(draw, (9.8, 1.4), (11.8, 3.2), [累加器 4 MiB\ 4096 行\ 每行 256 个\ 32 位累加值],
    new: true)
  unit(draw, (9.8, 0.2), (11.8, 1.0), [激活流水线])
  line((1.6, 3.2), (2.6, 3.2), stroke: 1pt + ink, mark: (start: ">", end: ">", fill: ink,
    scale: 0.6))
  line((1.6, 1.0), (2.6, 1.0), stroke: 1pt + accent, mark: ab)
  line((5.2, 3.0), (6.6, 3.0), stroke: 1pt + ink, mark: ar)
  line((5.2, 1.0), (6.0, 1.0), (6.0, 1.8), (6.6, 1.8), stroke: 1pt + accent, mark: ab)
  line((8.8, 2.3), (9.8, 2.3), stroke: 1pt + ink, mark: ar)
  line((10.8, 1.4), (10.8, 1.0), stroke: 1pt + accent, mark: ab)
  line((11.8, 0.6), (12.4, 0.6), (12.4, 4.4), (3.9, 4.4), (3.9, 4.0), stroke: 1pt + accent,
    mark: ab)
  content((6.6, 3.25), anchor: "south", small[每拍一行 256 个激活值])
  content((9.3, 3.25), anchor: "south", small[每拍一行部分和])
  content((8.0, 4.5), anchor: "south", small[算完的一层结果留在片上，不回主机])
  content((2.1, 1.15), anchor: "south", small(text(fill: accent)[只读\ 顺序取]))
  content((0.0, -0.3), anchor: "north-west", small[
    激活值留在统一缓冲区里，部分和落在累加器里，片外通路上只剩权重。])
})
