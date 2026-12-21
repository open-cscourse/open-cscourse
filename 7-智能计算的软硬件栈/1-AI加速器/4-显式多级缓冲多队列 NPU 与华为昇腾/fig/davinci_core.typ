// 华为昇腾达芬奇 AI Core 内部组织（左）与 910A/910B 矩向核解耦演进（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：单个达芬奇 AI Core
  rect((0, 0.2), (7.2, 4.7), radius: 0.12, stroke: 0.9pt + ink, fill: luma(250))
  content((3.6, 4.42), small[*达芬奇 AI Core（昇腾 910，Hot Chips 31）*])
  box_role(draw, (0.3, 3.62), (6.9, 4.18), tiny[*标量控制单元 + 事件同步模块*（顺序派发三条队列）], role: c_ctrl, w: 0.8pt)
  box_role(draw, (0.3, 2.55), (2.4, 3.4), align(center)[#tiny[*3D Cube*] \ #tiny[16×16×16\ 4096 MAC/拍]], role: c_comp, w: 0.9pt)
  box_role(draw, (2.6, 2.55), (4.6, 3.4), align(center)[#tiny[*向量单元*] \ #tiny[激活、归约\ 与格式转换]], role: c_comp, w: 0.8pt)
  box_role(draw, (4.8, 2.55), (6.9, 3.4), align(center)[#tiny[*MTE 搬运*] \ #tiny[随路转置、\ 补零与重排]], role: c_dma, w: 0.8pt)

  box_role(draw, (0.3, 1.48), (3.4, 2.3), align(center)[#tiny[*L0A / L0B / L0C（256 KB）*] \ #tiny[矩阵专属显式输入与累加]], role: c_mem, w: 0.7pt)
  box_role(draw, (3.6, 1.48), (6.9, 2.3), align(center)[#tiny[*统一缓冲 UB（256 KB）*] \ #tiny[向量存储与唯一出核通道]], role: c_mem, w: 0.7pt)
  box_role(draw, (0.3, 0.45), (6.9, 1.22), tiny[*L1 缓冲*（核内复用） ← 经片上 32 MB L2 连接 32 GB HBM], role: c_mem, dashed: true)

  // 右侧：910A 耦合 vs 910B 分离配比
  let rx = 7.8
  content((rx + 2.2, 4.42), small[*矩向算力配比演进*])
  box_role(draw, (rx, 2.55), (rx + 4.4, 4.05), align(center)[#tiny[*昇腾 910A（耦合单核）*] \ #tiny[32 个达芬奇核\ Cube 256 vs Vec 2 TFLOP/s\ 配比 128 比 1]], role: c_mem)
  line((rx + 2.2, 2.55), (rx + 2.2, 2.02), stroke: 1.0pt + c_ctrl, mark: arrow(c_ctrl))
  box_role(draw, (rx, 0.45), (rx + 4.4, 1.98), align(center)[#tiny[*昇腾 910B（核型解耦）*] \ #tiny[20 个矩阵核 + 40 个向量核\ Cube 294.9 vs Vec 9.2 TFLOP/s\ 配比 32 比 1（向量强 4 倍）]], role: c_comp)
})
