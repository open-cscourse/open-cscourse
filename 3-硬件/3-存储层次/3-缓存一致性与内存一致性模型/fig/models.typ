// 第 11 步：各种内存模型对不同地址的访存操作允许哪些重排。蓝色的“允许”表示这种重排可能被其他核观察到。
#import "common.typ": *
#show: base
#let yes = text(fill: accent, weight: "bold")[允许]
#let no = text(fill: luma(110))[不允许]
#let head(b) = text(weight: "bold", b)
#set text(size: 8pt)
#table(columns: (4.2cm, 3.3cm, 3.3cm, 3.5cm, 3.6cm), align: (left + horizon, center + horizon),
  inset: (x: 6pt, y: 5.5pt), stroke: 0.5pt + luma(180),
  fill: (x, y) => if y == 0 { accent.lighten(85%) } else if x == 0 { grey } else { white },
  head[对不同地址的两次访存，次序可以被打乱吗], head[顺序一致], head[x86-TSO], head[ARMv8（AArch64）], head[RISC-V RVWMO],
  [先写后读（Store→Load）], no, yes, yes, yes,
  [先写后写（Store→Store）], no, no, yes, yes,
  [先读后读（Load→Load）], no, no, yes, yes,
  [先读后写（Load→Store）], no, no, yes, yes,
  [地址依赖和数据依赖], [全部保持], [全部保持], [依赖被保持], [依赖被保持],
  [一个写对其他核的可见], [同时], [同时], [同时], [同时],
  [SB 测试出现 r1 = r2 = 0], no, yes, yes, yes,
  [MP 测试读到新标志和旧数据], no, no, yes, yes,
  [加强次序的指令], [不需要], [MFENCE，带 lock 前缀的指令], [DMB ISH 等屏障，LDAR 与 STLR], [fence，AMO 与 LR/SC 的 aq 与 rl 位],
)
