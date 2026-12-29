// 3.4.2 图2：RAID 5 轮转奇偶校验小写惩罚、重建窗口风险与里德-所罗门纠删码。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：RAID 5 轮转校验与小写惩罚 (0 .. 8.35)
  rect((0, 0), (8.35, 6.60), radius: 0.14, fill: panel, stroke: 0.8pt + ink)
  content((4.17, 6.20), anchor: "center", [RAID 5 轮转校验与小写四次访问])

  let dx = 1.94
  let x0 = 0.38
  for i in range(4) {
    let cx = x0 + i * dx
    box_node(draw, (cx, 5.15), (cx + 1.72, 5.72), tiny[磁盘 #i], bg: grey)
  }
  let rows = (
    (4.38, ("D0", false), ("D1", false), ("D2", false), ("P0", true)),
    (3.62, ("D3", false), ("D4", false), ("P1", true),  ("D5", false)),
  )
  for (ry, c0, c1, c2, c3) in rows {
    let cells = (c0, c1, c2, c3)
    for j in range(4) {
      let cx = x0 + j * dx
      let (lbl, isp) = cells.at(j)
      box_node(draw, (cx, ry), (cx + 1.72, ry + 0.62),
        tiny[#lbl],
        bg: if isp { bad.lighten(88%) } else { accent.lighten(90%) },
        c: if isp { bad } else { accent })
    }
  }

  // 读改写 4 次物理 I/O
  rect((0.30, 0.30), (8.05, 3.30), radius: 0.12, fill: white, stroke: 0.8pt + bad)
  content((4.17, 2.95), anchor: "center", small(text(fill: bad)[单块小写 $D_0 arrow D'_0$ 放大为 4 次物理 I/O]))

  box_node(draw, (0.55, 1.35), (3.88, 2.55),
    tiny[1. 两次物理预读 \ 读旧 $D_0$ 与 $P_0$],
    bg: accent.lighten(90%), c: accent)
  line((3.92, 1.95), (4.42, 1.95), stroke: 0.9pt + bad, mark: arrow(bad))
  box_node(draw, (4.46, 1.35), (7.80, 2.55),
    tiny[2. 两次物理回写 \ 写新 $D'_0$ 与 $P'_0$],
    bg: bad.lighten(90%), c: bad)

  box_node(draw, (0.55, 0.46), (7.80, 1.15),
    tiny[增量异或校验：$P'_0 = P_0 xor D_0 xor D'_0$], bg: panel, c: ink.lighten(30%))

  // 右栏：重建窗口风险与里德-所罗门纠删码 (8.75 .. 17.20)
  rect((8.75, 0), (17.20, 6.60), radius: 0.14, fill: panel, stroke: 0.8pt + ink)
  content((12.97, 6.20), anchor: "center", [大容量重建风险与里德-所罗门码])

  box_node(draw, (9.05, 4.15), (16.90, 5.72),
    tiny[#text(fill: bad)[20 TB 大盘重建窗口风险] \ 全盘扫描十余小时易遇不可恢复读错误 \ 或双盘并发损坏，需向双校验 RAID 6 演进],
    bg: bad.lighten(92%), c: bad)

  rect((9.05, 0.30), (16.90, 3.85), radius: 0.12, fill: white, stroke: 0.8pt + accent)
  content((12.97, 3.48), anchor: "center", small(text(fill: accent)[分布式 $(k + m)$ 里德-所罗门纠删码]))

  for i in range(4) {
    let bx = 9.30 + i * 1.10
    box_node(draw, (bx, 2.05), (bx + 0.96, 3.05), tiny[数据 \ $D_#(i+1)$], bg: accent.lighten(90%), c: accent)
  }
  line((13.72, 2.55), (14.32, 2.55), stroke: 0.85pt + accent, mark: arrow(accent))
  for j in range(2) {
    let bx = 14.42 + j * 1.12
    box_node(draw, (bx, 2.05), (bx + 0.98, 3.05), tiny[校验 \ $C_#(j+1)$], bg: okcol.lighten(90%), c: okcol)
  }

  box_node(draw, (9.30, 0.52), (16.65, 1.78),
    tiny[任意损毁 $m$ 块皆可由任选 $k$ 块线性重构 \ 如 $(8+3)$ 码仅增 37.5% 空间（三副本需增 200%）],
    bg: panel, c: accent)
})
