// 纳米孔原始电流直接量化哈希映射与 ReadUntil 自适应采样闭环
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 7.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 6.75), anchor: "center", [RawHash 原始电流哈希映射与自适应采样闭环])

  // 左侧：纳米孔传感物理源头
  boxnode(draw, (0.4, 2.15), (3.9, 5.75),
    small(text(fill: blue)[512 通道纳米孔\ 450 bp/s 穿孔\ 4 kHz 皮安电流\ 单孔反转电压]),
    bg: blue_bg, c: blue)

  // 上方慢路径：传统深度神经网络碱基识别
  line((3.9, 4.85), (4.7, 5.3), stroke: 0.85pt + redc, mark: arrow(redc))
  rect((4.7, 4.4), (17.2, 6.2), radius: 0.12, fill: red_bg, stroke: 0.8pt + redc)
  content((10.95, 5.86), anchor: "center", small(text(fill: redc)[传统慢路径：排队 4.50 s（2025 bp 已过孔），富集仅 3.48×]))

  boxnode(draw, (5.0, 4.62), (9.0, 5.5), tiny(text(fill: redc)[深度神经网络碱基识别]), bg: white, c: redc)
  line((9.0, 5.06), (9.6, 5.06), stroke: 0.8pt + redc, mark: arrow(redc))
  boxnode(draw, (9.6, 4.62), (12.8, 5.5), tiny(text(fill: redc)[输出 FASTQ 文本]), bg: white, c: redc)
  line((12.8, 5.06), (13.4, 5.06), stroke: 0.8pt + redc, mark: arrow(redc))
  boxnode(draw, (13.4, 4.62), (16.9, 5.5), tiny(text(fill: redc)[比对过晚失效]), bg: white, c: redc)

  // 下方快路径：RawHash 跳过文本层直配原始信号
  line((3.9, 3.05), (4.7, 2.55), stroke: 0.85pt + green, mark: arrow(green))
  rect((4.7, 1.3), (17.2, 3.95), radius: 0.12, fill: green_bg, stroke: 0.8pt + green)
  content((10.95, 3.58), anchor: "center", small(text(fill: green)[RawHash 快路径：前 180 bp 仅 0.40 s 裁决，1% 靶标富集 11.78×]))

  boxnode(draw, (5.0, 1.62), (8.6, 3.16),
    tiny(text(fill: green)[1. 阶梯事件分割\ 驻留均流去噪声\ 数据压缩十倍]),
    bg: white, c: green)
  line((8.6, 2.39), (9.1, 2.39), stroke: 0.8pt + green, mark: arrow(green))

  boxnode(draw, (9.1, 1.62), (12.9, 3.16),
    tiny(text(fill: blue)[2. 滑窗统计归一化\ $z_t = (e_t - mu) / sigma$\ 消除孔间漂移]),
    bg: blue_bg, c: blue)
  line((12.9, 2.39), (13.4, 2.39), stroke: 0.8pt + green, mark: arrow(green))

  boxnode(draw, (13.4, 1.62), (16.9, 3.16),
    tiny(text(fill: green)[3. 4 比特标量量化\ 打包信号哈希\ $O(1)$ 查电流库]),
    bg: white, c: green)

  // 底部反馈闭环箭头：电压反转弹出 99% 宿主 DNA
  line((15.15, 1.3), (15.15, 0.55), stroke: 0.9pt + orange)
  line((15.15, 0.55), (2.15, 0.55), stroke: 0.9pt + orange)
  line((2.15, 0.55), (2.15, 2.15), stroke: 0.9pt + orange, mark: arrow(orange))
  content((8.8, 0.85), anchor: "center", small(text(fill: orange)[0.40 s 命中宿主 → 单孔反转电压 0.20 s 弹出，孔道专测病原体]))
})
