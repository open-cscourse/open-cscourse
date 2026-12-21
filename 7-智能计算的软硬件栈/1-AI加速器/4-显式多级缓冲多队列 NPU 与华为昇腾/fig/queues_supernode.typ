// 三队列软件事件同步流水实测对照（左）与寒武纪 MLU 核簇 / CloudMatrix 光互连超节点（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左半：三队列串行 vs 事件同步异步
  content((3.0, 3.85), small[*三队列（MTE/Cube/Vector）同步实测*])
  box_role(draw, (0.0, 2.55), (6.0, 3.4), align(center)[#tiny[*串行阻塞等待（2368 拍，Cube 利用率 43.2%）*] \ #tiny[搬入 → 矩阵 → 向量 → 写回逐段排队]], role: c_ctrl)
  box_role(draw, (0.0, 1.3), (6.0, 2.15), align(center)[#tiny[*软件事件同步异步流水（1096 拍，Cube 利用率 93.4%）*] \ #tiny[MTE、Cube 与 Vector 跨块并行重叠，加速 2.16 倍]], role: c_comp)
  content((3.0, 0.65), tiny[同步写错不致算错结果，但会使流水塌陷、性能腰斩])

  // 右半：寒武纪 MLU 核簇与 CloudMatrix 超节点
  let rx = 6.8
  content((rx + 2.7, 3.85), small[*同类架构对照与光互连超节点*])
  box_role(draw, (rx, 2.25), (rx + 5.4, 3.4), align(center)[#tiny[*寒武纪 MLU 核簇分层（同类显式 NPU）*] \ #tiny[4 个 MLU 核 + 共享便笺 + 专用存储核组成一簇\ 核内含 ALU/VFU/TFU 与两条独立 DMA 队列]], role: c_mem)
  box_role(draw, (rx, 0.75), (rx + 5.4, 1.9), align(center)[#tiny[*华为 CloudMatrix 跨机柜光互连超节点*] \ #tiny[数百颗芯片跨十余机柜，超出铜缆距离改用全光互连\ 与 NVL72 机架铜背板共同追求超大单域高带宽]], role: c_inter, dashed: true)
})
