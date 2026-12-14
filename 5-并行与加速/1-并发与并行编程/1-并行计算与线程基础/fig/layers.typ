// 第 0 步：并行发生在哪一层，以及弗林按指令流与数据流的条数分出的四类机器。
// 左边自下而上是硬件自己挖的并行与程序员要自己写出来的并行，蓝色那一层是本小节的题目。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 6.0
  let rows = (
    ([请求级并行], [许多互不相关的请求同时在办], false),
    ([任务级并行], [几条执行流各做一件事，本小节], true),
    ([数据级并行], [一条指令作用在一组数据上], false),
    ([指令级并行], [流水线与超标量在一条指令流里找], false),
  )
  for (i, r) in rows.enumerate() {
    let y = 3.3 - i * 0.72
    unit(draw, (0, y), (2.1, y + 0.56), small(r.at(0)), new: r.at(2))
    content((2.3, y + 0.28), anchor: "west", small(r.at(1)))
  }
  line((2.15, 0.9), (2.15, 3.9), stroke: 0.8pt + ink, mark: arrow(ink))
  content((2.05, 3.95), anchor: "south-east", tiny[越往上越要程序员自己写])
  // 右边：弗林的四类
  let bx = 7.6
  let cw = 2.35
  let cell(cx, cy, title, body, new) = {
    unit(draw, (cx, cy), (cx + cw, cy + 1.2), align(center, {
      small(title); linebreak(); box(width: 2.15cm, tiny(body))
    }), new: new)
  }
  content((bx + cw, 4.45), anchor: "south", small[弗林 1966 年按两条流的条数分类])
  content((bx - 0.12, 3.3), anchor: "east", tiny[单指令流])
  content((bx - 0.12, 2.0), anchor: "east", tiny[多指令流])
  content((bx + cw / 2, 4.0), anchor: "south", tiny[单数据流])
  content((bx + cw * 1.5, 4.0), anchor: "south", tiny[多数据流])
  cell(bx, 2.7, [SISD], [普通的串行程序], false)
  cell(bx + cw, 2.7, [SIMD], [向量指令、GPU 的一束线程], false)
  cell(bx, 1.4, [MISD], [几乎没有真实机器], false)
  cell(bx + cw, 1.4, [MIMD], [多核处理器、集群], true)
  content((bx + cw, 1.2), anchor: "north", box(width: 4.6cm, tiny[
    本小节的机器是 MIMD，写法上通常是同一份程序跑在各条执行流上（SPMD）]))
  content((0, 0.6), anchor: "north-west", box(width: 13cm, small[
    这两张表回答的是不同的问题：左边问并行在哪一层被挖出来、由谁负责，
    右边问一台机器有几条指令流和几条数据流。一台多核机器的每个核内部仍然有指令级并行，
    每个核上还可以执行向量指令，三层是叠加的而不是互斥的。]))
})
