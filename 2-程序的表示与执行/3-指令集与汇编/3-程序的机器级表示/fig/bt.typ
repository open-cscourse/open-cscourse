// 帧指针把各层栈帧串成一条链，顺着它走一遍，每一层的返回地址落在上一层那个函数里。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 6.0), anchor: "west",
    small[开了帧指针以后，每一层栈帧的开头都是两个字：上一层的帧指针和本层的返回地址])
  let rows = (
    ([`report` 的帧], [落在 `bcell` 里]),
    ([`bcell` 的帧], [落在 `bdeep` 里]),
    ([`bdeep` 的帧], [落在 `bdeep` 里]),
  )
  for (k, (nm, note)) in rows.enumerate() {
    let y = 4.6 - k * 1.3
    content((2.5, y + 0.72), anchor: "west", small(nm))
    unit(draw, (2.5, y), (5.1, y + 0.56), small[保存的旧帧指针], new: true)
    unit(draw, (5.1, y), (7.7, y + 0.56), small[返回地址])
    line((7.85, y + 0.28), (8.8, y + 0.28), mark: arrow(ink), stroke: 0.7pt + ink)
    content((8.95, y + 0.28), anchor: "west", small(note))
    if k < 2 {
      // 本层保存的旧帧指针指向下一层要走到的那一帧
      line((3.8, y), (3.8, y - 0.37), stroke: 0.9pt + accent)
      line((3.8, y - 0.37), (2.1, y - 0.37), stroke: 0.9pt + accent)
      line((2.1, y - 0.37), (2.1, y - 1.02), stroke: 0.9pt + accent)
      line((2.1, y - 1.02), (2.45, y - 1.02), mark: arrow(accent), stroke: 0.9pt + accent)
    }
  }
  content((0, 3.3), anchor: "west", small[从当前的])
  content((0, 2.95), anchor: "west", small[帧指针出发])
  content((0, 1.1), anchor: "north-west", box(width: 13cm, small[
    把每一层的返回地址拿去查一张最小的符号表，就得到了调用栈。
    实测走出来的是 `bcell bdeep bdeep bdeep main`，省掉帧指针重编一次，同一段代码一层也走不动。]))
})
