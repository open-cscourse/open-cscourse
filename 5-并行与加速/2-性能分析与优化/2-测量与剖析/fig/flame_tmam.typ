// 5.2.2 调用栈统计采样火焰图与自顶向下微结构槽位分析（TMAM）对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半部 火焰图结构
  rect((0, 0.08), (6.65, 5.95), radius: 0.12, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((3.32, 5.62), anchor: "center", small[*调用栈聚合火焰图（横轴代表采样占比）*])

  unit(draw, (0.24, 1.10), (6.41, 1.72), tiny[`main()`（100% 采样命中）], bg: grey, c: ink)

  unit(draw, (0.24, 1.78), (0.92, 2.40), tiny[`io`], bg: accent.lighten(92%), c: accent)
  unit(draw, (0.96, 1.78), (6.41, 2.40), tiny[`train_step()`（90% 采样命中）], bg: accent.lighten(88%), c: accent)

  unit(draw, (0.96, 2.46), (2.06, 3.08), tiny[`decode`], bg: accent.lighten(92%), c: accent)
  unit(draw, (2.10, 2.46), (5.26, 3.08), tiny[*`gemm_pack`（50% 平顶）*], bg: warn.lighten(86%), c: warn, w: 0.95pt)
  unit(draw, (5.30, 2.46), (6.41, 3.08), tiny[`clip`], bg: accent.lighten(92%), c: accent)

  unit(draw, (1.02, 3.14), (2.00, 3.76), tiny[`memcpy`], bg: white, c: ink.lighten(25%))
  unit(draw, (5.36, 3.14), (6.35, 3.76), tiny[`norm`], bg: white, c: ink.lighten(25%))

  line((3.68, 4.30), (3.68, 3.14), stroke: 0.85pt + warn, mark: arrow(warn))
  unit(draw, (1.78, 4.32), (5.58, 5.18),
    tiny(text(fill: warn)[*顶层宽平顶即自身处理器热点*\ 函数正在栈顶执行且未调用子函数]),
    bg: warn.lighten(93%), c: warn)

  line((0.24, 0.82), (6.41, 0.82), stroke: 0.75pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.55))
  content((3.32, 0.45), anchor: "center", align(center, tiny[横轴按函数名字母序归并相同前缀调用栈\ 宽度对应采样周期份额，与时间先后顺序无关]))

  // 右半部 TMAM 流水线槽位树
  rect((6.92, 0.08), (13.86, 5.95), radius: 0.12, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((10.39, 5.62), anchor: "center", small[*自顶向下微结构槽位分解（TMAM）*])

  unit(draw, (7.85, 4.42), (12.93, 5.22),
    tiny[*总流水线发射槽位* $N = W times C_"total"$\ 宽度 $W$ 超标量核每周期提供 $W$ 个槽位],
    bg: grey, c: ink, w: 0.85pt)

  let x0 = 7.10
  let cw = 1.56
  let cg = 0.11
  let l1 = (
    ([*提交槽位*\ Retiring\ 有效退休指令], ok.lighten(90%), ok),
    ([*错误推测*\ Bad Spec.\ 误预测冲刷], warn.lighten(91%), warn),
    ([*前端受限*\ Frontend\ 取指译码饥饿], white, ink),
    ([*后端受限*\ Backend\ 执行访存停顿], accent.lighten(88%), accent),
  )

  for i in range(4) {
    let xi = x0 + i * (cw + cg)
    let item = l1.at(i)
    line((10.39, 4.42), (xi + cw / 2, 3.82), stroke: 0.75pt + ink, mark: arrow(ink))
    unit(draw, (xi, 2.38), (xi + cw, 3.80), tiny(item.at(0)), bg: item.at(1), c: item.at(2), w: 0.85pt)
  }

  let xb = x0 + 3 * (cw + cg) + cw / 2
  line((xb, 2.38), (8.80, 1.76), stroke: 0.8pt + accent, mark: arrow(accent))
  line((xb, 2.38), (12.02, 1.76), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.14, 0.36), (10.32, 1.74),
    tiny[*访存受限 Memory*\ 缓存缺失与主存等待\ 写缓冲满引发的停顿],
    new: true, w: 0.85pt)

  unit(draw, (10.50, 0.36), (13.68, 1.74),
    tiny[*核心受限 Core*\ 运算端口争用与排队\ 长延迟指令依赖停顿],
    bg: accent.lighten(94%), c: accent, w: 0.85pt)
})
