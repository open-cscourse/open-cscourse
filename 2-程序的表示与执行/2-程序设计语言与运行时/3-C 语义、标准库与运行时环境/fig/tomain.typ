// 第 1 步：把 C 运行时加回来，从入口到 main 的那条路。蓝色是这一步新加入的部分。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let y = 3.2
  let h = 0.72
  let boxes = (
    (0.0, 2.2, [`_start`\ #small[11 条指令]], false),
    (2.5, 2.9, [`__libc_start_main`], true),
    (5.7, 2.2, [`call_init`], true),
    (8.2, 2.9, [`__libc_start_call_main`], true),
    (11.4, 1.6, [`main`], false),
  )
  for (x, w, body, new) in boxes {
    unit(draw, (x, y), (x + w, y + h), align(center, small(body)), new: new)
  }
  for (x, w, _, _) in boxes.slice(0, 4) {
    line((x + w, y + h / 2), (x + w + 0.3, y + h / 2), stroke: 0.8pt + ink, mark: arrow(ink))
  }
  content((0, y + h + 0.3), anchor: "west", small[实测从 `main` 往回数，调用栈正好四层])

  // 各自做的事
  let caption(x, w, title, items) = {
    content((x, 2.6), anchor: "west", small(title))
    for (k, it) in items.enumerate() {
      let by = 2.05 - k * 0.5
      rect((x, by), (x + w, by + 0.4), radius: 0.05, stroke: 0.7pt + accent,
        fill: accent.lighten(90%))
      content((x + 0.15, by + 0.2), anchor: "west", small(text(fill: accent, it)))
    }
  }
  caption(0, 4.4, [登记退出时要做的事], ("把 rtld_fini 排进退出处理函数",))
  caption(4.9, 4.3, [按次序调用初始化函数], (
    "先调用 .init 一节里的 _init",
    "再走 .init_array，实测三项",
  ))
  caption(9.6, 3.4, [调用 main], ("返回后把返回值交给 exit",))
  line((3.6, 3.2), (3.6, 2.5), stroke: 0.7pt + accent, mark: arrow(accent))
  line((6.8, 3.2), (6.8, 2.5), stroke: 0.7pt + accent, mark: arrow(accent))
  line((11.0, 3.2), (11.0, 2.5), stroke: 0.7pt + accent, mark: arrow(accent))

  // init_array 的三项
  content((4.9, 1.15), anchor: "west", small[实测这三项依次是])
  let items = (("early，优先级 101", 2.8), ("frame_dummy，编译器放的", 3.3), ("ctor，默认优先级", 2.6))
  let bx = 4.9
  for (k, (it, w)) in items.enumerate() {
    rect((bx, 0.35), (bx + w, 0.75), radius: 0.05, stroke: 0.7pt + accent,
      fill: accent.lighten(94%))
    content((bx + w / 2, 0.55), small(text(fill: accent, it)))
    if k > 0 { line((bx - 0.25, 0.55), (bx, 0.55), stroke: 0.6pt + accent, mark: arrow(accent)) }
    bx = bx + w + 0.25
  }
  line((5.6, 1.5), (5.6, 0.83), stroke: 0.7pt + accent, mark: arrow(accent))
})
