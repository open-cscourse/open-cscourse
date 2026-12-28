// 4.3.9 图 3 Chord 指状表倍增跳路由与 Kademlia 异或前缀树 k 桶架构。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏 0.0 .. 6.85, 高 6.50
  rect((0.0, 0.0), (6.85, 6.50), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((3.42, 6.20), [#small[*A. Chord 6 位环指状表路由与稳定化*]])

  let cx = 2.02
  let cy = 3.72
  let r = 1.48
  circle((cx, cy), radius: r, stroke: 0.9pt + ink.lighten(35%), fill: white)

  let pt(id, rad) = {
    let ang = (90.0 - id * 360.0 / 64.0) * 1deg
    (cx + rad * calc.cos(ang), cy + rad * calc.sin(ang))
  }

  for (id, col) in ((4, accent), (14, ink), (21, ink), (32, ink), (38, amb), (48, amb), (56, okc)) {
    let p = pt(id, r)
    circle(p, radius: 0.21, fill: col.lighten(85%), stroke: 0.9pt + col)
    content(p, [#tiny[*#str(id)*]])
  }
  let pk = pt(54, r - 0.38)
  content(pk, text(fill: warn)[#tiny[`K=54`]])

  line(pt(4, r - 0.20), pt(38, r - 0.20), stroke: 1.1pt + accent, mark: arrow(accent))
  line(pt(38, r - 0.20), pt(48, r - 0.20), stroke: 1.0pt + amb, mark: arrow(amb))
  line(pt(48, r + 0.02), pt(56, r + 0.02), stroke: (paint: okc, thickness: 0.9pt, dash: "dashed"), mark: arrow(okc))

  unit(draw, (3.82, 3.12), (6.63, 5.86),
    [#tiny[*节点 4 指状表*]\ #tiny[`+1..+8 -> 14`]\ #tiny[`+16 (20) -> 21`]\ #tiny[`+32 (36) -> 38`]\ #tiny[查 `54` 跳 `4->38->48`]\ #tiny[`48` 返回后继 `56`]],
    new: true)

  unit(draw, (3.82, 1.62), (6.63, 2.86),
    [#tiny[*动态入网稳定化*]\ #tiny[`stabilize` 查后继前驱]\ #tiny[`notify` 闭合双向环]],
    bg: white)

  unit(draw, (0.22, 0.22), (6.63, 1.32),
    [#tiny[*每跳至少折半剩余顺时针环距*]\ #tiny[仅维护 $O(log N)$ 邻居，期望 $1 / 2 log_2 N$ 跳定位目标]],
    bg: okc.lighten(90%), c: okc)

  // 右栏 7.15 .. 14.00, 高 6.50
  rect((7.15, 0.0), (14.00, 6.50), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((10.57, 6.20), [#small[*B. Kademlia 异或前缀树与长寿优先 k 桶*]])

  unit(draw, (7.38, 4.78), (13.77, 5.86),
    [#tiny[*对称异或度量* $d(x, y) = x xor y = d(y, x)$]\ #tiny[收到任意入站请求即可顺带学习对端路由信息]],
    new: true)

  unit(draw, (7.38, 2.94), (10.42, 4.56),
    [#tiny[*异或前缀树拆桶*]\ #tiny[高位相同越多距离越近]\ #tiny[近处子树细粒度拆分]\ #tiny[远处子树合入单 `k` 桶]],
    bg: white)

  unit(draw, (10.68, 2.94), (13.77, 4.56),
    [#tiny[*长寿优先 k 桶替换*]\ #tiny[队首放最早见过老节点]\ #tiny[桶满先探活队首老节点]\ #tiny[老节点在线则拒收新客]],
    bg: amb.lighten(90%), c: amb)

  unit(draw, (7.38, 1.60), (13.77, 2.70),
    [#tiny[*契合帕累托在线时长分布*]\ #tiny[已在线越久继续存活率越高，抵御女巫节点冲刷]],
    bg: white)

  unit(draw, (7.38, 0.22), (13.77, 1.32),
    [#tiny[*迭代并行 $alpha$ 查找*（常取 $alpha = 3$）]\ #tiny[每轮并发询问异或最近的 $alpha$ 个节点，规避死节点超时]],
    bg: okc.lighten(90%), c: okc)
})
