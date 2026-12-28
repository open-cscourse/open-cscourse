// COO、CSR、BSR 稀疏格式对比与 SpMM 按非零元均衡划分示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let hw = 6.74
  let gap = 0.48
  let W = 2 * hw + gap  // 13.96 cm

  // 左半框 稀疏存储格式演进
  rect((0, 0.55), (hw, 5.45), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((hw / 2, 5.12), anchor: "center", text(fill: accent)[*稀疏矩阵存储格式演进（以非零元数 `nnz` 计）*])

  unit(draw, (0.24, 3.65), (hw - 0.24, 4.78),
    tiny[*坐标格式（COO）*\ 显式存储行号、列号与数值三个等长数组\ 需 `2 * nnz` 个整型索引，适合构造排序但访存零散],
    bg: white, c: ink.lighten(25%), w: 0.75pt)

  unit(draw, (0.24, 2.25), (hw - 0.24, 3.40),
    tiny[*压缩稀疏行格式（CSR）*\ 用长 `M + 1` 的行指针 `row_ptr` 替代重复行号\ 省去近半索引，但逐标量间接寻址仍难喂满张量核心],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (0.24, 0.78), (hw - 0.24, 2.00),
    tiny[*块压缩稀疏行格式（BSR，微块尺寸 $b_r times b_c$）*\ 每个非零微块仅存一个块列号，索引开销摊薄 $b_r b_c$ 倍\ 微块内连续合并加载，可直接调用张量核心矩阵乘指令],
    new: true, w: 0.85pt)

  // 右半框 SpMM 幂律长尾负载均衡
  let x2 = hw + gap
  rect((x2, 0.55), (x2 + hw, 5.45), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(97%))
  content((x2 + hw / 2, 5.12), anchor: "center", text(fill: warn)[*幂律行长分布下 SpMM 的线程块划分对比*])

  unit(draw, (x2 + 0.24, 3.30), (x2 + hw - 0.24, 4.78),
    tiny[*朴素按行均分（每线程块固定负责若干行）*\ 现实图与剪枝矩阵中少数重行独占数千非零元\ 大批短行线程块瞬间结束，整卡被单个重行拖尾\ 合并访存退化且流式多处理器利用率极低],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  line((x2 + hw / 2, 3.30), (x2 + hw / 2, 2.82), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (x2 + 0.24, 0.78), (x2 + hw - 0.24, 2.78),
    tiny[*按非零元总数均衡划分（Merge-based SpMM）*\ 将总非零元 `nnz` 均分为等长工作片分给各线程块\ 线程块在 `row_ptr` 上做 $O(log M)$ 二分查找定位起止行\ 超长重行拆给多个线程块协同归约，彻底消除长尾空等],
    new: true, w: 0.85pt)

  content((W / 2, 0.18), anchor: "center",
    small[BSR 解决微观张量核心映射与索引摊薄问题，按非零元均分则解决宏观跨线程块的幂律负载失衡问题])
})
