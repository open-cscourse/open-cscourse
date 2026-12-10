// 第 1 步：MSI 协议的状态图。实线是本核读写引起的转移，虚线是监听到其他核的总线事务引起的转移。
#import "fsm.typ": *
#show: base
#canvas(length: 0.75cm, {
  import draw: *
  let I = (0, 0)
  let S = (17, 0)
  let M = (8.5, -10)
  state(draw, I, [I]); state(draw, S, [S]); state(draw, M, [M])
  let dd = (dash: "dashed")
  // 本核的读写（实线，蓝色）和监听到的事务（虚线，深色）
  edge(draw, I, S, [读 / 发出 BusRd], c: accent, side: 1, gap: 0.5)
  edge(draw, S, I, [BusRdX 或 BusUpgr / 无动作], c: ink, side: 1, gap: 0.5, ..dd)
  edge(draw, I, M, [写 /\ 发出 BusRdX], c: accent, side: 1, along: 0.4)
  edge(draw, M, I, [BusRdX /\ 写回主存], c: ink, side: 1, along: 0.5, ..dd)
  edge(draw, S, M, [写 /\ 发出 BusUpgr], c: accent, side: 1, along: 0.5)
  edge(draw, M, S, [BusRd /\ 写回主存], c: ink, side: 1, along: 0.4, ..dd)
  loop(draw, S, (1, 0), [读 / 无动作\ BusRd / 无动作], c: ink)
  loop(draw, M, (0, -1), [读、写 / 无动作], c: ink)
})
