// 第 0 步：八个进程把梯度发给 0 号进程，由它加完再逐个发回。
// 消息条数与字节数由 ../code/r0.c 实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左边：七个进程交出自己的梯度
  for i in range(7) {
    let y = 3.0 - i * 0.52
    unit(draw, (0, y), (1.5, y + 0.4), small[进程 #(i + 1)])
    line((1.5, y + 0.2), (3.6, 1.5), mark: arrow(warn), stroke: 0.5pt + warn)
  }
  unit(draw, (3.6, 1.1), (5.4, 1.9), small[进程 0\ 收 7K 发 7K], new: true, w: 1.2pt)
  // 右边：结果再逐个发回去
  for i in range(7) {
    let y = 3.0 - i * 0.52
    unit(draw, (7.5, y), (9.0, y + 0.4), small[进程 #(i + 1)])
    line((5.4, 1.5), (7.5, y + 0.2), mark: arrow(warn), stroke: 0.5pt + warn)
  }
  content((2.55, 3.55), small[归约：7 条消息]) 
  content((6.45, 3.55), small[广播：7 条消息])
  content((0, -0.95), anchor: "north-west", note(9.0cm)[八个进程、每个进程 1 MiB 的梯度时，总共 14 条消息、112 MiB 的流量，其中整整 112 MiB 都要穿过 0 号进程这一个点：它收 56 MiB、发 56 MiB，是其余进程各自经手的七倍。进程数每加一倍，它的负担也加一倍。])
})
