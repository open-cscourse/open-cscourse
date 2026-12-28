// 近存计算（PNM）系统架构、软硬协同挑战与访存受限负载卸载收益边界。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 近存计算架构与带宽解锁 (0 .. 7.15)
  rect((0, 0), (7.15, 6.25), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.58, 5.95), anchor: "center", text(fill: accent)[*近存计算（PNM）位置与系统支撑机制*])

  // 主机侧 vs 窄通道 vs 近存高带宽侧
  unit(draw, (0.25, 4.62), (2.25, 5.55),
    tiny[*主机 CPU / GPU*\ 大缓存与重型核], bg: white, c: ink, w: 0.8pt)

  line((2.25, 5.08), (3.48, 5.08), stroke: 1.1pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.65))
  content((2.86, 5.40), anchor: "center", tiny(text(fill: warn)[*片外窄通道*]))
  content((2.86, 4.74), anchor: "center", tiny(text(fill: warn)[百 pJ/bit]))

  rect((3.48, 3.38), (6.92, 5.62), radius: 0.10, fill: accent.lighten(93%), stroke: 0.85pt + accent)
  content((5.20, 5.38), anchor: "center", tiny(text(fill: accent)[*HBM 堆栈或 DIMM 内部高并发域*]))
  for b in range(3) {
    let bx = 3.66 + b * 1.06
    unit(draw, (bx, 4.52), (bx + 0.94, 5.12), tiny[存储体组 #(b+1)], bg: white, c: ink, w: 0.7pt)
    line((bx + 0.47, 4.52), (bx + 0.47, 4.18), stroke: 0.8pt + okcol, mark: (start: "stealth", end: "stealth", fill: okcol, scale: 0.58))
  }
  unit(draw, (3.66, 3.52), (6.74, 4.18),
    tiny[*近存处理核（三维逻辑层 SIMD / DIMM DPU）*\ 紧邻存储体吃满 4 至 16 倍内部聚合带宽],
    bg: okcol.lighten(88%), c: okcol, w: 0.8pt)

  // 三大系统架构挑战
  unit(draw, (0.25, 2.25), (6.92, 3.16),
    tiny[*一、虚拟地址转换* 配备近存轻量 TLB、共享 IOMMU 页表或大页段映射],
    bg: white, c: ink, w: 0.75pt)
  unit(draw, (0.25, 1.24), (6.92, 2.15),
    tiny[*二、缓存一致性* 卸载前批量刷回、CXL 一致性协议或乐观延迟冲突检测],
    bg: white, c: ink, w: 0.75pt)
  unit(draw, (0.25, 0.22), (6.92, 1.13),
    tiny[*三、数据分块对齐* 消除跨体 64 B 交错打散，按近存核私有存储体对齐布局],
    new: true, w: 0.75pt)

  // 右栏 卸载收益边界与典型负载 (7.45 .. 14.20)
  rect((7.45, 0), (W, 6.25), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.82, 5.95), anchor: "center", text(fill: accent)[*近存卸载收益边界与优势应用象限*])

  // 二维象限示意（横轴算术强度，纵轴工作集相对末级缓存规模）
  line((8.15, 1.65), (13.85, 1.65), stroke: 0.9pt + ink, mark: arrow(ink))
  line((8.15, 1.65), (8.15, 5.45), stroke: 0.9pt + ink, mark: arrow(ink))
  content((11.05, 1.32), anchor: "center", tiny[*算术强度（每字节访存对应的运算次数）由低向高*])
  content((7.80, 3.55), anchor: "center", tiny[工\ 作\ 集\ 规\ 模])

  // 左上象限：PNM 黄金收益区
  unit(draw, (8.32, 3.58), (11.15, 5.38),
    align(center)[#text(fill: okcol)[*近存计算黄金加速区*]\
      #tiny[超末级缓存且强访存受限\ 大模型解码 GEMV（1 至 2）\ 图遍历、列过滤、嵌入查表]],
    bg: okcol.lighten(88%), c: okcol, w: 0.85pt)

  // 右上象限：主机算力主导区
  unit(draw, (11.32, 3.58), (13.78, 5.38),
    align(center)[#text(fill: warn)[*主机加速器占优区*]\
      #tiny[高算术强度算力受限核\ 大批量稠密矩阵乘 GEMM\ 主机张量核峰值远超近存]],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  // 下半象限：主机片上缓存驻留区
  unit(draw, (8.32, 1.82), (13.78, 3.38),
    align(center)[*主机片上 SRAM 缓存驻留占优区*\
      #tiny[工作集小于 CPU / GPU 末级缓存（命中率逾九成）\ 片上缓存带宽与延迟均优于近存，卸载反而徒增刷回通信开销]],
    bg: white, c: ink, w: 0.8pt)

  unit(draw, (7.68, 0.22), (13.98, 1.05),
    tiny[*判定铁律* 仅当工作集击穿主机缓存、算术强度低于交叉点且跨体归约轻量时卸载获益],
    new: true, w: 0.75pt)
})
