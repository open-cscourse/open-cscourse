// 第 1 步：八个进程的二项树归约与广播，每一轮下面标出有几条链路在工作。
// 各轮的链路数由 ../code/r1.c 实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let px(r) = r * 1.18
  // 归约：三轮，配对距离依次为 1、2、4
  let pairs = (
    ((1, 0), (3, 2), (5, 4), (7, 6)),
    ((2, 0), (6, 4)),
    ((4, 0),),
  )
  for s in range(3) {
    let y = 2.55 - s * 0.95
    for r in range(8) {
      let busy = pairs.at(s).any(p => p.at(0) == r or p.at(1) == r)
      unit(draw, (px(r), y), (px(r) + 0.95, y + 0.4), small[#r],
        new: busy, bg: if busy { accent.lighten(85%) } else { grey })
    }
    for p in pairs.at(s) {
      let (from, to) = p
      line((px(from) + 0.475, y + 0.42), (px(from) + 0.475, y + 0.62),
        (px(to) + 0.475, y + 0.62), (px(to) + 0.475, y + 0.42),
        mark: arrow(accent), stroke: 0.7pt + accent)
    }
    content((-0.2, y + 0.2), anchor: "east", small[第 #(s + 1) 轮])
    content((px(8) + 0.1, y + 0.2), anchor: "west",
      small(text(fill: if s == 2 { warn } else { ink })[#pairs.at(s).len() 条链路在工作]))
  }
  content((-0.2, 2.95), anchor: "east", small[归约])
  content((-0.2, -0.15), anchor: "east", small[广播])
  // 广播：把上面三轮倒过来走，图上只画箭头方向相反
  for s in range(3) {
    let y = -0.5 - s * 0.55
    let ps = pairs.at(2 - s)
    for p in ps {
      let (to, from) = p
      line((px(from) + 0.475, y + 0.3), (px(from) + 0.475, y + 0.1),
        (px(to) + 0.475, y + 0.1), (px(to) + 0.475, y + 0.3),
        mark: arrow(ink), stroke: 0.5pt + ink)
    }
    content((px(8) + 0.1, y + 0.2), anchor: "west", small[#ps.len() 条链路])
  }
  content((-1.6, -2.3), anchor: "north-west", note(12.0cm)[蓝色是这一轮在收发的进程。归约三轮里工作的链路数是 4、2、1，广播反过来是 1、2、4：最后一轮只剩一条链路在动，另外七条闲着。总流量与集中式一样是 2(N−1)K，但最忙的那个进程只经手 log₂N 份数据，八个进程时从七份降到三份。])
})
