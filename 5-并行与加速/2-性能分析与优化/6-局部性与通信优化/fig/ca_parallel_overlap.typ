#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (8.6, 7.6), radius: 0.16, fill: accent.lighten(95%), stroke: 0.85pt + accent)
  content((4.3, 7.08), anchor: "center", text(fill: accent)[统一通信下界与多维划分])

  box_node(draw, (0.35, 5.45), (8.25, 6.60),
    tiny[垂直存储层与水平节点统一通信下界 \
      #small[$W_"comm" = Omega("FLOPs" \/ sqrt(M_"local"))$]],
    bg: white, c: accent)

  let my = 2.75
  let ms = 1.92

  content((1.55, 5.02), anchor: "center", tiny(text(fill: bad)[1D 行块]))
  for r in range(4) {
    let fc = if r == 2 { bad.lighten(64%) } else { white }
    rect((0.59, my + r * (ms / 4)), (0.59 + ms, my + (r + 1) * (ms / 4)),
      fill: fc, stroke: 0.6pt + ink)
  }
  box_node(draw, (0.35, 0.55), (2.75, 2.30),
    tiny[收全阵 $B$ \ $Theta(N^2)$], bg: bad.lighten(92%), c: bad)

  content((4.30, 5.02), anchor: "center", tiny(text(fill: okcol)[2D 棋盘]))
  for r in range(4) {
    for c in range(4) {
      let fc = if (r == 2 and c == 1) { okcol.lighten(55%) } else if (r == 2 or c == 1) { okcol.lighten(85%) } else { white }
      rect((3.34 + c * (ms / 4), my + r * (ms / 4)),
        (3.34 + (c + 1) * (ms / 4), my + (r + 1) * (ms / 4)), fill: fc, stroke: 0.55pt + ink)
    }
  }
  box_node(draw, (3.10, 0.55), (5.50, 2.30),
    tiny[行列广播 \ $Theta(N^2 \/ sqrt(P))$],
    bg: okcol.lighten(91%), c: okcol)

  content((7.05, 5.02), anchor: "center", tiny(text(fill: purple)[2.5D 划分]))
  box_node(draw, (5.85, my), (8.25, my + ms),
    tiny[$c$ 层三维网格],
    bg: purple.lighten(88%), c: purple)
  box_node(draw, (5.85, 0.55), (8.25, 2.30),
    tiny[$c$ 份副本 \ $Theta(N^2 \/ sqrt(c P))$],
    bg: purple.lighten(92%), c: purple)

  rect((9.0, 0), (17.6, 7.6), radius: 0.16, fill: okcol.lighten(95%), stroke: 0.85pt + okcol)
  content((13.3, 7.08), anchor: "center", text(fill: okcol)[非阻塞双缓冲重叠流水线])

  rect((9.35, 4.55), (17.25, 6.55), radius: 0.14, fill: white, stroke: 0.8pt + bad)
  content((13.3, 6.12), anchor: "center",
    tiny(text(fill: bad)[阻塞串行：$T_"comp" + T_"comm"$]))
  box_node(draw, (9.65, 4.90), (12.00, 5.72), tiny[算块 $k$], bg: okcol.lighten(84%), c: okcol)
  box_node(draw, (12.15, 4.90), (14.45, 5.72), tiny[等 $k+1$], bg: gold.lighten(84%), c: gold)
  box_node(draw, (14.60, 4.90), (16.95, 5.72), tiny[算 $k+1$], bg: okcol.lighten(84%), c: okcol)

  rect((9.35, 0.55), (17.25, 4.15), radius: 0.14, fill: white, stroke: 0.8pt + okcol)
  content((13.3, 3.72), anchor: "center",
    tiny(text(fill: okcol)[乒乓双缓冲：$max(T_"comp", T_"comm")$]))

  content((9.55, 2.85), anchor: "west", tiny[算力])
  box_node(draw, (10.75, 2.45), (13.75, 3.25),
    tiny[算 `buf[0]`], bg: okcol.lighten(80%), c: okcol)
  box_node(draw, (13.95, 2.45), (16.95, 3.25),
    tiny[算 `buf[1]`], bg: okcol.lighten(80%), c: okcol)

  content((9.55, 1.80), anchor: "west", tiny[DMA])
  box_node(draw, (10.75, 1.40), (13.35, 2.20),
    tiny[收 `buf[1]`], bg: accent.lighten(84%), c: accent)
  box_node(draw, (13.95, 1.40), (16.55, 2.20),
    tiny[收 `buf[0]`], bg: accent.lighten(84%), c: accent)

  content((13.3, 0.92), anchor: "center",
    tiny[异步 `MPI_Irecv` 预取下一块以隐藏通信耗时])
})
