// 第 5 步：参数服务器与全归约的差别。左边所有流量都穿过中心节点，右边每个进程只和邻居
// 通信。红色标出成为瓶颈的那条路。字节数的推导见 8.1.2。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：参数服务器
  unit(draw, (1.25, 1.88), (3.55, 2.42), tiny[参数服务器], col: warn, bg: warn.lighten(88%))
  for i in range(4) {
    let x = i * 1.25
    unit(draw, (x, 0.3), (x + 1.05, 0.8), tiny[工作节点 #i])
    line((x + 0.4, 0.8), (1.45 + i * 0.25 + 0.3, 1.88), mark: arrow(warn), stroke: 0.9pt + warn)
    line((2.3 + i * 0.25 + 0.3, 1.88), (x + 0.75, 0.8), mark: arrow(ink), stroke: 0.7pt + ink)
  }
  content((2.4, 2.58), anchor: "south", small[中心化的做法，中心节点经手 $2N K$ 字节])
  content((-0.35, 0.55), anchor: "east", tiny[推梯度])
  content((2.4, -0.1), anchor: "north", tiny[拉参数])
  // 右：环形全归约
  let cx = 8.1
  let cy = 1.35
  let pos = ((cx, cy + 0.95), (cx + 1.15, cy), (cx, cy - 0.95), (cx - 1.15, cy))
  for i in range(4) {
    unit(draw, (pos.at(i).at(0) - 0.55, pos.at(i).at(1) - 0.25),
      (pos.at(i).at(0) + 0.55, pos.at(i).at(1) + 0.25), tiny[进程 #i], new: true)
  }
  for i in range(4) {
    let a = pos.at(i)
    let b = pos.at(calc.rem(i + 1, 4))
    line((a.at(0) + (b.at(0) - a.at(0)) * 0.4, a.at(1) + (b.at(1) - a.at(1)) * 0.4),
      (a.at(0) + (b.at(0) - a.at(0)) * 0.6, a.at(1) + (b.at(1) - a.at(1)) * 0.6),
      mark: arrow(accent), stroke: 1pt + accent)
  }
  content((cx, cy + 1.42), anchor: "south", small[对等的做法，每个进程经手 $2(N-1)K slash N$ 字节])
  content((-0.9, -0.5), anchor: "north-west", note(13.2cm)[参数服务器把参数存在中心节点上，工作节点算完梯度推上去、更新后再把参数拉回来；一步里中心节点要经手 $2N K$ 字节，而每个工作节点只经手 $2K$，节点一多中心节点的带宽就先到顶，即便把参数按键区间分片存到多台服务器上，总流量也还是正比于节点数。全归约没有中心节点，每个进程经手的字节数与进程数几乎无关。])
})
