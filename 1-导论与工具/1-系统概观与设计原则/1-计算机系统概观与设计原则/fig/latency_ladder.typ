// 寄存器、各级缓存、主存、闪存与跨机网络横跨八个数量级的延迟带宽阶梯。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((2.2, 7.6), anchor: "center", [*存储与互连层级*])
  content((7.1, 7.6), anchor: "center", [*对数延迟阶梯*])
  content((12.05, 7.6), anchor: "center", [*典型延迟与带宽*])
  content((15.9, 7.6), anchor: "center", [*体感（1 ns 折 1 秒）*])

  let rows = (
    (6.35, [寄存器与 L1 缓存], 5.15, [0.3–1 ns | > 10 TB/s], [约 1 秒], accent.lighten(88%), accent),
    (5.30, [L2 / L3 片上缓存], 6.05, [4–12 ns | 1–3 TB/s], [约 10 秒], accent.lighten(92%), accent),
    (4.25, [主存 DRAM / HBM], 7.05, [60–100 ns | 0.1–8 TB/s], [约 1.5 分钟], soft, ink),
    (3.20, [机间高速网 RDMA], 8.05, [2–20 us | 50–100 GB/s], [约 4 小时], soft, ink),
    (2.15, [固态闪存盘 NVMe], 8.85, [20–100 us | 5–14 GB/s], [约 1 天], bad.lighten(94%), bad),
    (1.10, [跨洋广域网络], 9.75, [100–150 ms | < 1 GB/s], [约 4 年], bad.lighten(89%), bad),
  )

  for (yc, name, bx1, metric, human, fc, sc) in rows {
    box_node(draw, (0.3, yc - 0.42), (4.1, yc + 0.42), small[#name], fill_c: white, stroke_c: ink)
    rect((4.35, yc - 0.34), (bx1, yc + 0.34), radius: 0.08, fill: fc, stroke: 0.8pt + sc)
    box_node(draw, (10.0, yc - 0.42), (14.2, yc + 0.42), small[#metric], fill_c: white, stroke_c: line_grey)
    box_node(draw, (14.45, yc - 0.42), (17.35, yc + 0.42), small[#human], fill_c: fc, stroke_c: sc)
  }

  box_node(draw, (0.3, -0.35), (17.35, 0.48),
    small[八个数量级延迟落差引发抽象泄漏：L1 命中率从 99% 降至 90%，平均访存耗时即从 2 ns 恶化至 11 ns],
    fill_c: bad.lighten(93%), stroke_c: bad)
})
