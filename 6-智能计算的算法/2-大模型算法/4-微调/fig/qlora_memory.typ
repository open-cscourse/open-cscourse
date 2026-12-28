// 6.2.4 QLoRA 4 比特 NF4 双重量化数据流与 700 亿参数模型静态显存账本对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左侧面板 QLoRA 存储与计算精度分离（0 .. 7.12 cm）
  rect((0, 0.06), (7.12, 6.42), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(97%))
  content((3.56, 6.08), anchor: "center", text(fill: accent)[*QLoRA 存储与计算精度分离架构*])

  // 4-bit NF4 主干与双重量化块（加高至 1.66 cm，充裕容纳 4 至 5 行）
  unit(draw, (0.24, 3.98), (4.14, 5.64),
    tiny[*4 比特 NF4 冻结主干 $W_0^"NF4"$*\ 按正态分布等概率分位点编码\ 每 64 个权重独立分块归一化\ 常驻显存仅约 `4.13 bit`/参数],
    bg: grey, c: ink, w: 0.85pt)

  unit(draw, (4.36, 3.98), (6.88, 5.64),
    tiny[*双重量化常数*\ 一级存为 `FP8`\ 每 256 块共享\ 二级 `FP32` 因子\ 开销降约 75%],
    new: true, w: 0.8pt)
  line((4.36, 4.81), (4.14, 4.81), stroke: 0.8pt + accent, mark: arrow(accent))

  // 片上反量化为 BF16
  unit(draw, (0.24, 2.34), (4.14, 3.44),
    tiny[*片上即时反量化至 BF16*\ 算子内临时还原半精度矩阵乘\ 算完即释放，不写回全局显存],
    bg: white, c: accent, w: 0.85pt)
  line((2.19, 3.98), (2.19, 3.44), stroke: 0.8pt + accent, mark: arrow(accent))

  // BF16 LoRA 旁路
  unit(draw, (4.36, 2.06), (6.88, 3.64),
    tiny[*BF16 可训旁路*\ $(A, B)$ 全程半精度\ 承接全部反向梯度\ 主干保持零梯度],
    bg: ok_c.lighten(90%), c: ok_c, w: 0.85pt)

  // 分页优化器与 CPU 换页
  unit(draw, (0.24, 0.28), (4.14, 1.56),
    tiny[*分页优化器（Paged AdamW）*\ 仅存极少量旁路参数 FP32 状态\ 激活峰值时自动换页防显存溢出],
    new: true, w: 0.8pt)
  unit(draw, (4.54, 0.28), (6.88, 1.56),
    tiny[*CPU 主机内存*\ 统一虚拟内存页\ 按需换入与换出],
    bg: white, c: ink, w: 0.8pt)
  line((4.36, 2.06), (3.15, 1.56), stroke: 0.8pt + ok_c, mark: arrow(ok_c))
  line((4.14, 0.92), (4.54, 0.92), stroke: 0.8pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.68))

  // 右侧面板 700 亿参数（70B）模型静态显存定量对比（7.42 .. 14.18 cm）
  let rx = 7.42
  let rw = 6.76
  rect((rx, 0.06), (rx + rw, 6.42), radius: 0.12, stroke: 0.85pt + ink.lighten(25%), fill: white)
  content((rx + rw / 2, 6.08), anchor: "center", [*700 亿参数（70B）模型静态训练显存账本*])

  // 方案 1 全参数混合精度微调 1120.0 GB
  content((rx + 0.22, 5.52), anchor: "west", tiny[*1. 全参数混合精度微调（16 B/参数，合计 `1120.0 GB`）*])
  unit(draw, (rx + 0.22, 4.58), (rx + 2.24, 5.26), tiny[BF16 权+梯\ `280.0 GB`], bg: warn.lighten(88%), c: warn, w: 0.8pt)
  unit(draw, (rx + 2.24, 4.58), (rx + rw - 0.22, 5.26), tiny[FP32 主权重 + AdamW 一二阶矩\ `840.0 GB`（超单机 8×80GB）], bg: warn.lighten(94%), c: warn, w: 0.8pt)

  // 方案 2 BF16 主干 LoRA 142.6 GB
  content((rx + 0.22, 4.16), anchor: "west", tiny[*2. BF16 主干 + LoRA（可训 1.6 亿，合计 `142.6 GB`）*])
  unit(draw, (rx + 0.22, 3.22), (rx + 3.86, 3.90), tiny[冻结 BF16 主干 `140.0 GB`], bg: grey, c: ink, w: 0.8pt)
  unit(draw, (rx + 3.86, 3.22), (rx + 5.82, 3.90), tiny[LoRA 全状态\ `2.56 GB`], new: true, w: 0.8pt)
  content((rx + rw / 2, 2.90), anchor: "center", tiny(text(fill: warn)[优化器降百倍，但半精度主干仍超单张 80 GB 显卡]))

  // 方案 3 NF4 双重量化 QLoRA 38.7 GB
  content((rx + 0.22, 2.42), anchor: "west", tiny(text(fill: ok_c)[*3. NF4 双重量化 QLoRA（可训 1.6 亿，合计 `38.7 GB`）*]))
  unit(draw, (rx + 0.22, 1.46), (rx + 2.24, 2.16), tiny[NF4+DQ 主干\ `36.11 GB`], bg: accent.lighten(88%), c: accent, w: 0.85pt)
  unit(draw, (rx + 2.24, 1.46), (rx + 4.02, 2.16), tiny[LoRA 全状态\ `2.56 GB`], bg: ok_c.lighten(88%), c: ok_c, w: 0.85pt)

  line((rx + 4.38, 1.36), (rx + 4.38, 2.26), stroke: (paint: ok_c, thickness: 0.9pt, dash: "dashed"))
  content((rx + 4.50, 1.81), anchor: "west", tiny(text(fill: ok_c)[单张 48GB / 80GB\ 显卡容量边界]))

  // 底部 7B 总结拆为两行，严格在框内
  unit(draw, (rx + 0.22, 0.24), (rx + rw - 0.22, 1.16),
    tiny[*70 亿（7B）模型同理*，静态显存由全参 `112.0 GB`\ 骤降至 QLoRA `3.87 GB`，单张消费级显卡即可流畅微调],
    bg: ok_c.lighten(92%), c: ok_c, w: 0.8pt)
})
