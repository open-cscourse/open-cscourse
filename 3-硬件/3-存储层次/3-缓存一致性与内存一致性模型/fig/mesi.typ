// 第 2 步：MESI 协议的状态图。新增的 E 状态和与它有关的转移用蓝色画出，原有的转移用深色画出。
#import "fsm.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let I = (0, 0)
  let S = (22, 0)
  let M = (11, -5)
  let E = (11, -17)
  state(draw, I, [I], new: false); state(draw, S, [S], new: false)
  state(draw, M, [M], new: false); state(draw, E, [E])
  let dd = (dash: "dashed")
  edge(draw, I, S, [读，别的核有副本 / 发出 BusRd], c: accent, side: 1)
  edge(draw, S, I, [BusRdX 或 BusUpgr / 无动作], side: 1, ..dd)
  edge(draw, I, M, [写 /\ 发出 BusRdX], side: 1, off: 0.4, along: 0.4)
  edge(draw, M, I, [BusRdX /\ 写回主存], side: 1, off: 0.4, along: 0.6, ..dd)
  edge(draw, S, M, [写 /\ 发出 BusUpgr], side: 1, off: 0.4, along: 0.5)
  edge(draw, M, S, [BusRd /\ 写回主存], side: 1, off: 0.4, along: 0.4, ..dd)
  edge(draw, I, E, [读，别的核没有副本 / 发出 BusRd], c: accent, side: -1, along: 0.45)
  edge(draw, E, I, [BusRdX /\ 无动作], c: accent, side: -1, along: 0.45, ..dd)
  edge(draw, E, M, [写 / 无动作], c: accent, side: -1, off: 0)
  edge(draw, E, S, [BusRd / 无动作], c: accent, side: -1, off: 0, ..dd)
})
