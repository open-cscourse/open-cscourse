// 字节码执行帧拦截、微秒级守卫检查、图断裂三段接力与超限即时回退构成的动静统一闭环。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 入口与守卫检查
  unit(draw, (0.0, 2.65), (2.35, 3.75),
    align(center)[宿主函数调用\ #tiny[字节码执行帧入口]])
  unit(draw, (3.05, 2.50), (6.35, 3.90),
    align(center)[#text(size: 6.6pt, weight: "bold", fill: accent)[微秒级 C++ 守卫检查]\ #tiny[核对形状、步长、类型、设备]\ #tiny[以及捕获时读取的分支标志]],
    new: true)
  line((2.35, 3.20), (3.05, 3.20), stroke: 0.9pt + ink, mark: arrow(ink))

  // 快路径 守卫全部命中
  unit(draw, (7.75, 2.65), (13.30, 3.75),
    align(center)[#text(size: 6.8pt, weight: "bold", fill: accent)[直达缓存中的已编译高速子图]\ #tiny[脱离解释器逐算子查表，整段连续执行核函数]],
    new: true)
  line((6.35, 3.20), (7.75, 3.20), stroke: 1.15pt + accent, mark: arrow(accent))
  content((7.05, 3.35), anchor: "south", text(size: 5.8pt, weight: "bold", fill: accent)[全部命中])

  // 失配分支 向下判断缓存上限
  unit(draw, (3.05, 0.65), (6.35, 1.70),
    align(center)[字节码符号模拟捕获\ #tiny[或泛化符号维度重编译入库]])
  line((4.85, 2.50), (4.85, 1.70), stroke: 0.85pt + warn, mark: arrow(warn))
  content((5.00, 2.12), anchor: "west", text(size: 5.8pt, fill: warn)[守卫失配（未超上限）])

  // 遇到动态数据分支触发图断裂三段接力
  rect((7.35, 0.40), (13.30, 1.95), radius: 0.11, stroke: 0.9pt + accent, fill: accent.lighten(95%))
  content((7.55, 1.70), anchor: "west", text(size: 6.1pt, weight: "bold", fill: accent)[遇张量数值分支或外部调用时触发图断裂接力])
  unit(draw, (7.52, 0.60), (9.22, 1.40), align(center)[编译子图 1\ #tiny[算出真实张量]], new: true, bg: white)
  unit(draw, (9.52, 0.60), (11.22, 1.40), align(center)[退回解释器\ #tiny[求值动态分支]], bg: white)
  unit(draw, (11.52, 0.60), (13.12, 1.40), align(center)[编译子图 2\ #tiny[接管后续片段]], new: true, bg: white)
  line((9.22, 1.00), (9.52, 1.00), stroke: 0.8pt + ink, mark: arrow(ink))
  line((11.22, 1.00), (11.52, 1.00), stroke: 0.8pt + accent, mark: arrow(accent))
  line((6.35, 1.18), (7.35, 1.18), stroke: 0.85pt + accent, mark: arrow(accent))

  // 超限即时回退（沿宿主函数调用框下方空白通道平滑左折，绝不穿越框线）
  unit(draw, (0.0, 0.65), (2.45, 1.70),
    align(center)[#text(size: 6.3pt, weight: "bold", fill: warn)[即时回退立即执行]\ #tiny[阻断重编译风暴]\ #tiny[无条件保数值精确]],
    bg: warn.lighten(93%), stroke-col: warn)
  line((3.55, 2.50), (3.55, 2.12), (1.22, 2.12), (1.22, 1.70),
    stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((2.38, 2.22), anchor: "south", text(size: 5.7pt, fill: warn)[频繁抖动超上限])
})
