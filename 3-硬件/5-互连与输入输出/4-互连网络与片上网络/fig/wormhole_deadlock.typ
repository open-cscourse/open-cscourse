// 3.5.4 微片三级切分、存储转发与虫孔交换流水对比及通道依赖死锁破环图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏外框 (0 .. 6.90)
  rect((0, 0), (6.90, 6.10), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((3.45, 5.82), anchor: "center", small[*微片三级切分、信用流控与虫孔交换时空流水*])

  // 左上 报文->包->微片 与 信用闭环
  rect((0.18, 3.62), (6.72, 5.52), radius: 0.10, fill: white, stroke: 0.7pt + accent.lighten(30%))
  content((3.45, 5.30), anchor: "center", tiny(text(fill: accent)[*数据包切分为头、体、尾微片（Flit）与信用（Credit）返还*]))

  unit(draw, (0.32, 4.38), (1.76, 5.02), tiny[*头微片 `H`*\ 目的坐标建路], bg: warn.lighten(88%), c: warn)
  unit(draw, (1.84, 4.38), (3.24, 5.02), tiny[*体微片 `B1`*\ 纯数据净荷], new: true)
  unit(draw, (3.32, 4.38), (4.72, 5.02), tiny[*体微片 `B2`*\ 纯数据净荷], new: true)
  unit(draw, (4.80, 4.38), (6.56, 5.02), tiny[*尾微片 `T`*\ 沿途释放资源], bg: okcol.lighten(88%), c: okcol)

  unit(draw, (0.32, 3.74), (2.34, 4.24), tiny[*上游计数* 剩信用], bg: accent.lighten(90%), c: accent)
  unit(draw, (4.06, 3.74), (6.56, 4.24), tiny[*下游浅缓冲* $>= T_"CRT"$], bg: okcol.lighten(90%), c: okcol)
  line((2.36, 4.10), (4.04, 4.10), stroke: 0.8pt + accent, mark: arrow(accent))
  content((3.20, 4.24), anchor: "center", tiny(text(fill: accent)[发微片扣 1]))
  line((4.04, 3.86), (2.36, 3.86), stroke: 0.8pt + okcol, mark: arrow(okcol))
  content((3.20, 3.70), anchor: "center", tiny(text(fill: okcol)[出队回传 +1]))

  // 左下 存储转发 vs 虫孔交换 时空图
  rect((0.18, 0.16), (6.72, 3.46), radius: 0.10, fill: accent.lighten(96%), stroke: 0.7pt + accent.lighten(30%))
  content((3.45, 3.22), anchor: "center", tiny(text(fill: accent)[*跨 3 跳传 4 微片包的零负载延迟对比（横轴为时间拍）*]))

  // SAF
  content((0.32, 2.86), anchor: "west", tiny(text(fill: warn)[*存储转发（SAF）* 收齐整包再发，延迟 $H times L_f = 12$ 拍]))
  let x0 = 1.15
  let sw = 0.42
  let labs = ("H", "B1", "B2", "T")
  for h in range(3) {
    let y = 2.48 - h * 0.34
    content((0.70, y + 0.12), anchor: "center", tiny[跳#str(h + 1)])
    for f in range(4) {
      let xx = x0 + (h * 4 + f) * sw
      rect((xx, y), (xx + sw - 0.03, y + 0.25), radius: 0.04, fill: warn.lighten(86%), stroke: 0.55pt + warn)
      content((xx + sw / 2 - 0.015, y + 0.125), anchor: "center", tiny[#labs.at(f)])
    }
  }

  // Wormhole
  content((0.32, 1.48), anchor: "west", tiny(text(fill: okcol)[*虫孔交换* 微片级紧跟流水，延迟 $H + L_f - 1 = 6$ 拍]))
  for h in range(3) {
    let y = 1.08 - h * 0.34
    content((0.70, y + 0.12), anchor: "center", tiny[跳#str(h + 1)])
    for f in range(4) {
      let xx = x0 + (h + f) * sw
      let fc = if f == 0 { warn.lighten(85%) } else if f == 3 { okcol.lighten(85%) } else { accent.lighten(85%) }
      rect((xx, y), (xx + sw - 0.03, y + 0.25), radius: 0.04, fill: fc, stroke: 0.55pt + accent)
      content((xx + sw / 2 - 0.015, y + 0.125), anchor: "center", tiny[#labs.at(f)])
    }
  }
  unit(draw, (3.85, 0.30), (6.56, 1.28),
    tiny[*虫孔受阻特征*\ 头微片遇堵停顿时\ 体微片跨多跳原地占线],
    bg: white, c: warn)

  // 右栏外框 (7.15 .. 14.20)
  rect((7.15, 0), (14.20, 6.10), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((10.67, 5.82), anchor: "center", small[*通道依赖图（CDG）环形死锁与禁转弯破环路由*])

  // 右上 4 节点顺时针互锁死锁
  rect((7.35, 3.16), (14.00, 5.52), radius: 0.10, fill: warn.lighten(95%), stroke: 0.7pt + warn.lighten(30%))
  content((10.67, 5.30), anchor: "center", tiny(text(fill: warn)[*1. 虫孔交换 4 包顺时针互等形成通道依赖闭环死锁*]))

  unit(draw, (7.60, 4.44), (8.76, 4.98), tiny[*R01* 北西], bg: white, c: ink)
  unit(draw, (9.96, 4.44), (11.12, 4.98), tiny[*R11* 北东], bg: white, c: ink)
  unit(draw, (7.60, 3.36), (8.76, 3.90), tiny[*R00* 南西], bg: white, c: ink)
  unit(draw, (9.96, 3.36), (11.12, 3.90), tiny[*R10* 南东], bg: white, c: ink)

  line((8.78, 4.71), (9.94, 4.71), stroke: 1.0pt + warn, mark: arrow(warn))
  content((9.36, 4.94), anchor: "center", tiny(text(fill: warn)[`C1` 占东等南]))
  line((10.54, 4.42), (10.54, 3.92), stroke: 1.0pt + warn, mark: arrow(warn))
  content((10.44, 4.17), anchor: "east", tiny(text(fill: warn)[`C2` 等西]))
  line((9.94, 3.63), (8.78, 3.63), stroke: 1.0pt + warn, mark: arrow(warn))
  content((9.36, 3.40), anchor: "center", tiny(text(fill: warn)[`C3` 占西等北]))
  line((8.18, 3.92), (8.18, 4.42), stroke: 1.0pt + warn, mark: arrow(warn))
  content((8.28, 4.17), anchor: "west", tiny(text(fill: warn)[`C0` 等东]))

  unit(draw, (11.42, 3.28), (13.86, 5.06),
    tiny(text(fill: warn)[*环形等待链*\ `C0->C1->C2->C3`\ 闭环互锁停顿\ *无死锁充要条件*\ 依赖图无环或具逃逸网]),
    bg: white, c: warn)

  // 右下 XY 维序路由与 West-First 转弯模型破环
  rect((7.35, 0.16), (14.00, 3.00), radius: 0.10, fill: okcol.lighten(95%), stroke: 0.7pt + okcol.lighten(30%))
  content((10.67, 2.74), anchor: "center", tiny(text(fill: okcol)[*2. 二维网格 8 种 90 度转弯裁剪破环（维序路由与转弯模型）*]))

  unit(draw, (7.52, 0.30), (10.62, 2.48),
    tiny[*XY 维序路由（确定性）*\ 先走完水平 X（东或西）\ 归零后再转垂直 Y（北或南）\ #text(fill: okcol)[允许 4 种 `X->Y` 转弯]\ #text(fill: warn)[*禁止全部 4 种 `Y->X` 转弯*]\ 顺逆双环各断两处零死锁],
    bg: white, c: okcol)

  unit(draw, (10.78, 0.30), (13.86, 2.48),
    tiny[*西向优先（West-First）*\ 需往西走的包必须先向西\ 转向南北东后即禁再向西\ #text(fill: okcol)[保留 6 种转弯可绕拥塞]\ #text(fill: warn)[*仅禁止 `北->西` 与 `南->西`*]\ 配逃逸虚通道支持全自适应],
    bg: white, c: accent)
})
