// 4.3.2 物理时钟偏斜倒置、标量与向量时钟偏序判定及因果组播缓冲机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 物理时钟因果倒置与标量对比向量时钟 (0 .. 7.12)
  rect((0, 0.10), (7.12, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.56, 6.14), anchor: "center", [*物理时钟偏斜倒置与逻辑时钟因果刻画*])

  // 上框 物理墙上时钟偏斜引发回帖早于原帖
  unit(draw, (0.20, 4.72), (6.92, 5.82),
    tiny[*物理墙上时钟偏斜引发“回帖早于原帖”倒置*\
      节点 A 时钟偏快 `T=105ms` 发帖，经 `4ms` 达 B\
      节点 B 时钟慢 `15ms`，本地 `T=94ms` 回帖导致逆序],
    bg: warn.lighten(91%), c: warn)

  // 中部 三节点时空线对比 Lamport L 与 Vector Clock V
  let yA = 4.18
  let yB = 3.22
  let yC = 2.26
  content((0.55, yA), anchor: "center", tiny[*节点 A*])
  content((0.55, yB), anchor: "center", tiny[*节点 B*])
  content((0.55, yC), anchor: "center", tiny[*节点 C*])
  line((1.05, yA), (6.85, yA), stroke: 0.85pt + ink, mark: arrow(ink))
  line((1.05, yB), (6.85, yB), stroke: 0.85pt + ink, mark: arrow(ink))
  line((1.05, yC), (6.85, yC), stroke: 0.85pt + ink, mark: arrow(ink))

  // 事件 a 在 A (x=1.85)
  circle((1.85, yA), radius: 0.10, fill: accent, stroke: 0.8pt + accent)
  content((1.95, yA + 0.28), anchor: "center", tiny(text(fill: accent)[$a$ `L=1 [1,0,0]`]))

  // 事件 b 在 B (x=4.10) 收到 a 的消息 (标签置于节点线下方避免压斜线)
  line((1.93, yA - 0.06), (4.00, yB + 0.08), stroke: 0.85pt + accent, mark: arrow(accent))
  circle((4.10, yB), radius: 0.10, fill: accent, stroke: 0.8pt + accent)
  content((4.15, yB - 0.30), anchor: "center", tiny(text(fill: accent)[$b$ `L=2 [1,1,0]`]))

  // 事件 c 在 C (x=2.70) 独立并发发生
  circle((2.70, yC), radius: 0.10, fill: purple, stroke: 0.8pt + purple)
  content((2.70, yC - 0.30), anchor: "center", tiny(text(fill: purple)[$c$ `L=1 [0,0,1]`]))

  // 事件 d 在 A (x=5.75) 收到 b 的消息
  line((4.19, yB + 0.06), (5.66, yA - 0.08), stroke: 0.85pt + okcol, mark: arrow(okcol))
  circle((5.75, yA), radius: 0.10, fill: okcol, stroke: 0.8pt + okcol)
  content((5.65, yA + 0.28), anchor: "center", tiny(text(fill: okcol)[$d$ `L=3 [2,1,0]`]))

  // 下框 标量单向蕴含对比向量充要刻画
  unit(draw, (0.20, 0.28), (6.92, 1.66),
    tiny[*标量单向蕴含* $a -> b => L(a) < L(b)$，$L(c) < L(b)$ 却无因果\
      *向量充要刻画* $V(a) < V(b) <=> a -> b$（逐维 $<=$ 且有维 $<$）\
      `[1,1,0]` 与 `[0,0,1]` 互不支配 $=> b parallel c$ *精准识别并发*],
    new: true)

  // 右栏 因果组播暂存交付缓冲与 HLC 混合时钟 (7.38 .. 14.18)
  rect((7.38, 0.10), (W, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.78, 6.14), anchor: "center", [*因果组播交付缓冲与混合逻辑时钟*])

  // 因果组播乱序暂存示意 (不用 1. 行首避免 Typst 列表缩进)
  unit(draw, (7.58, 3.28), (13.98, 5.82),
    tiny[*向量时钟因果组播拦截乱序回帖（节点 C 初态 `[0,0,0]`）*\
      第一步 B 回帖 `V=[1,1,0]` 抢先达 C，满足 `V[B]=C[B]+1`\
      但前置维 `V[A]=1 > C[A]=0`，表明所评原帖尚未到达\
      $=>$ *投入挂起缓冲队列*，严禁提前向上层交付回帖\
      第二步 待 A 原帖 `[1,0,0]` 达 C，先交付原帖更新 `[1,0,0]`\
      再扫描解锁挂起队列，按因果序交付回帖推进至 `[1,1,0]`],
    bg: okcol.lighten(90%), c: okcol)

  // 混合逻辑时钟 HLC
  unit(draw, (7.58, 1.78), (13.98, 3.08),
    tiny[*混合逻辑时钟 HLC 二元组 `(l, c)`*\
      物理分量 $l <- max(l, "pt", l_m)$ 紧贴墙上时间供按秒快照查询\
      时钟回拨或同毫秒并发时递增逻辑分量 $c$ 保严格因果单调],
    new: true)

  // Chandy-Lamport 全局快照
  unit(draw, (7.58, 0.28), (13.98, 1.58),
    tiny[*Chandy-Lamport 全局一致性快照边界*\
      沿可靠先进先出信道广播标记 `Marker`，记录本地状态及各入边\
      标记前在途报文，切出无“收包先于发包”的因果一致割集],
    bg: white, c: purple)
})
