#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.5, 7.6), radius: 0.16, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((8.75, 7.18), anchor: "center", [*NVLink 与 NVSwitch 多卡高带宽无阻塞全互连织物*])

  // 左栏对比：传统 PCIe 树形迂回瓶颈（0.35 .. 4.95）
  rect((0.35, 0.35), (4.95, 6.65), radius: 0.14, fill: white, stroke: 0.8pt + bad)
  content((2.65, 6.25), anchor: "center", small(text(fill: bad)[*传统 PCIe 树形瓶颈*]))

  boxnode(draw, (0.75, 4.80), (4.55, 5.80),
    [CPU 根复合体 / 交换机\ #tiny[上行汇聚带宽受限]], bg: bad.lighten(92%), c: bad)

  line((1.70, 4.80), (1.70, 3.85), stroke: 0.85pt + bad, mark: barrow(bad))
  line((3.60, 4.80), (3.60, 3.85), stroke: 0.85pt + bad, mark: barrow(bad))

  boxnode(draw, (0.65, 2.75), (2.55, 3.85), [GPU 0\ #tiny[`x16`]], bg: grey, c: ink)
  boxnode(draw, (2.75, 2.75), (4.65, 3.85), [GPU 7\ #tiny[`x16`]], bg: grey, c: ink)

  boxnode(draw, (0.65, 0.65), (4.65, 2.35),
    small[单向不足 64 GB/s\ 多卡全规约争抢树根\ 计算阵列停顿等通信], bg: bad.lighten(94%), c: bad)

  // 右栏主体：NVLink + NVSwitch 全对全无阻塞交叉织物（5.45 .. 17.15）
  rect((5.45, 0.35), (17.15, 6.65), radius: 0.14, fill: white, stroke: 0.85pt + okcol)
  content((11.30, 6.25), anchor: "center", small(text(fill: okcol)[*NVLink 点对点链路 + NVSwitch 全交叉交换网*]))

  // 顶排 4 组代表 GPU 节点 (GPU 0, GPU 1, GPU 2, GPU 7)
  let gpus = ((5.85, "GPU 0"), (8.75, "GPU 1"), (11.65, "GPU 2"), (14.55, "GPU 7"))
  let sws = ((6.10, "NVSwitch 0"), (9.65, "NVSwitch 1"), (13.20, "NVSwitch K"))

  // 全互连斜线网格（先画线以免遮挡文字框）
  for g in gpus {
    let gx = g.at(0) + 1.10
    for s in sws {
      let sx = s.at(0) + 1.65
      line((gx, 4.65), (sx, 3.10), stroke: 0.75pt + accent.lighten(25%))
    }
  }

  for g in gpus {
    let gx = g.at(0)
    boxnode(draw, (gx, 4.65), (gx + 2.20, 5.80),
      [#g.at(1)\ #tiny[HBM 显存]], bg: okcol.lighten(90%), c: okcol)
  }
  content((13.98, 5.22), anchor: "center", small[...])

  for s in sws {
    let sx = s.at(0)
    boxnode(draw, (sx, 1.95), (sx + 3.30, 3.10),
      [#s.at(1)\ #tiny[全交叉与网内规约]], bg: accent.lighten(90%), c: accent)
  }

  boxnode(draw, (5.85, 0.65), (16.75, 1.65),
    small[任意两卡无阻塞显存语义直访，单卡双向带宽达 900 GB/s 至 1.8 TB/s],
    bg: okcol.lighten(92%), c: okcol)
})
