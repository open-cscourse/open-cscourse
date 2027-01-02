// NVMe 固态盘存储内原位过滤（GenStore）与端到端性能能耗对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 7.3), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 6.85), anchor: "center", [NVMe 固态盘存储内原位过滤（GenStore）截断数据搬运墙])

  // 上行：传统主机全量搬运（300 GiB 全穿 PCIe）
  rect((0.4, 4.15), (17.2, 6.35), radius: 0.12, fill: red_bg, stroke: 0.8pt + redc)
  content((8.8, 5.98), anchor: "center", small(text(fill: redc)[传统主机路径：300 GiB 全量跨 PCIe（纯 DP 加速 100× 仍受阿姆达尔封顶仅 1.66×）]))

  boxnode(draw, (0.7, 4.4), (4.6, 5.65), small(text(fill: redc)[NAND 闪存\ 300 GiB 读段]), bg: white, c: redc)
  line((4.6, 5.02), (6.4, 5.02), stroke: 0.85pt + redc, mark: arrow(redc))
  content((5.5, 5.36), anchor: "center", tiny(text(fill: redc)[6 GiB/s]))
  boxnode(draw, (6.4, 4.4), (11.5, 5.65), small(text(fill: redc)[PCIe + DRAM 搬运 50 s\ 搬运耗电 28.8 kJ]), bg: white, c: redc)
  line((11.5, 5.02), (12.3, 5.02), stroke: 0.85pt + redc, mark: arrow(redc))
  boxnode(draw, (12.3, 4.4), (16.9, 5.65), small(text(fill: redc)[主机初筛 70 s + DP 80 s\ 合计 200 s / 72.8 kJ]), bg: white, c: redc)

  // 下行：GenStore 存储内原位拦截（盘内 24 GiB/s 拦截 85%）
  rect((0.4, 0.45), (17.2, 3.75), radius: 0.12, fill: green_bg, stroke: 0.8pt + green)
  content((8.8, 3.38), anchor: "center", small(text(fill: green)[GenStore 盘内过滤 + 近内存 + 脉动协同：端到端 13.93 s（提速 14.35×，降耗 8.85×）]))

  boxnode(draw, (0.7, 0.8), (4.2, 3.0),
    small(text(fill: green)[盘内多通道 NAND\ 聚合带宽 24 GiB/s\ 12.5 s 顺序扫完]),
    bg: white, c: green)
  line((4.2, 1.9), (4.9, 1.9), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (4.9, 0.8), (9.9, 3.0),
    small(text(fill: blue)[固态盘主控原位过滤\ 顺扫终结精确匹配读段\ 拦截无种子离群读段 85%]),
    bg: blue_bg, c: blue)
  line((9.9, 1.9), (11.7, 1.9), stroke: 0.85pt + green, mark: arrow(green))
  content((10.8, 2.28), anchor: "center", tiny(text(fill: green)[仅 45 GiB]))

  boxnode(draw, (11.7, 0.8), (16.9, 3.0),
    small(text(fill: green)[幸存 15% 疑难读段\ HBM 初筛 1.31 s + 脉动 0.12 s\ 总能耗骤降至 8.23 kJ]),
    bg: white, c: green)
})
