// 第 5 步：并行程序设计的四步，以及本小节的三次改动各落在哪一步。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ([问题], [要算的那个积分], false),
    ([分解 decomposition], [切成互不相关的子问题，关键是找出依赖和没有依赖的地方], false),
    ([分配 assignment], [把子问题交给哪条工作线程：静态分好，还是运行时领取与窃取], true),
    ([编排 orchestration], [通信、同步、数据在内存里的摆放，以及任务之间的次序], false),
    ([映射 mapping], [工作线程落到哪个硬件执行现场，由操作系统或运行时决定], true),
  )
  for (i, (name, text_, hot)) in rows.enumerate() {
    let y = 4.0 - i * 0.95
    unit(draw, (0, y), (3.2, y + 0.62), small(name), new: hot)
    content((3.45, y + 0.31), anchor: "west", tiny(text_))
    if i > 0 {
      line((1.6, y + 0.62 + 0.33), (1.6, y + 0.62), stroke: 0.9pt + ink, mark: arrow(ink))
    }
  }
  content((11.6, 2.4), anchor: "west", box(width: 2.6cm, tiny(text(fill: accent)[
    本小节的三次改动都落在这两步上：细分、窃取、定粒度改的是分配，
    把线程绑到哪个逻辑处理器改的是映射。])))
  line((11.5, 2.4), (10.4, 2.4), stroke: 0.8pt + accent)
  line((10.4, 2.4), (10.4, 3.26), stroke: 0.8pt + accent, mark: arrow(accent))
  line((10.4, 2.4), (10.4, 0.62), stroke: 0.8pt + accent, mark: arrow(accent))
  content((0, 0.0), anchor: "north-west", box(width: 13.5cm, small[
    四步是写一个并行程序的四个决定，各自解决一件事。
    每一步可以由程序员做，也可以交给编译器、运行时或者硬件：
    本小节的工作窃取调度器就是把分配这一步整个接管了过去。]))
})
