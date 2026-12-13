// 第 1 步的另一半：main 返回之后还要经过谁的手。蓝色是 exit 负责的那几件事。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let y = 2.9
  let h = 0.7
  unit(draw, (0, y), (1.7, y + h), small[`main` 返回])
  unit(draw, (2.2, y), (4.0, y + h), small[`exit(状态码)`], new: true)
  unit(draw, (4.5, y), (7.9, y + h), small[逆序调用退出处理函数], new: true)
  unit(draw, (8.4, y), (11.1, y + h), small[冲刷并关闭所有流], new: true)
  unit(draw, (11.6, y), (13.6, y + h), small[`exit_group`])
  for x in (1.7, 4.0, 7.9, 11.1) {
    line((x, y + h / 2), (x + 0.5, y + h / 2), stroke: 0.8pt + ink, mark: arrow(ink))
  }

  // 退出处理函数表，按注册的相反次序
  content((4.5, 2.45), anchor: "west", small[实测的调用次序])
  let items = ("atexit-后注册", "atexit-先注册", "rtld_fini，走 .fini_array，调用 dtor")
  for (k, it) in items.enumerate() {
    let by = 1.9 - k * 0.5
    rect((4.5, by), (9.9, by + 0.4), radius: 0.05, stroke: 0.7pt + accent,
      fill: accent.lighten(92%))
    content((4.65, by + 0.2), anchor: "west", small(text(fill: accent, it)))
    content((10.05, by + 0.2), anchor: "west",
      small[#if k == 2 [最早登记，所以最后执行] else []])
  }
  line((6.2, 2.9), (6.2, 2.35), stroke: 0.7pt + accent, mark: arrow(accent))

  // _exit 绕过中间两步
  line((0.85, 2.9), (0.85, 0.25), (12.6, 0.25), (12.6, 2.9),
    stroke: (paint: warn, thickness: 0.9pt, dash: "dashed"), mark: arrow(warn))
  content((6.7, 0.15), anchor: "north",
    small(text(fill: warn)[程序直接调用 `_exit` 或 `_Exit` 时走这一条，实测缓冲区里的那一行就此丢掉]))
})
