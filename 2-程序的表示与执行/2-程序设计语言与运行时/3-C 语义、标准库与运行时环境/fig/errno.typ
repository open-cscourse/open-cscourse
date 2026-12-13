// 第 3 步：返回值说失败、errno 说原因，而 errno 是每个线程各一份的。蓝色是实测结果。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 一次失败的调用
  unit(draw, (0, 4.6), (2.6, 5.3), small[`fopen(路径, "r")`])
  line((2.6, 5.1), (3.4, 5.1), stroke: 0.8pt + ink, mark: arrow(ink))
  line((2.6, 4.8), (3.4, 4.8), stroke: 0.8pt + accent, mark: arrow(accent))
  content((3.5, 5.1), anchor: "west", small[返回 `NULL`，只说“失败了”])
  content((3.5, 4.8), anchor: "west", small(text(fill: accent)[`errno` 变成 2，说“为什么失败”]))
  unit(draw, (9.6, 4.6), (13.4, 5.3),
    align(center, small[`strerror(2)` 与 `perror` 给出\ `No such file or directory`]), new: true)
  line((9.2, 4.8), (9.6, 4.8), stroke: 0.8pt + accent, mark: arrow(accent))

  // 每个线程一份
  content((0, 4.05), anchor: "west", small[`errno` 具有线程存储期，实测三个线程各有一份])
  let th = (("主线程", "0x7fa68c869700", "这里还没有调用失败"),
            ("线程甲", "0x7fa68c8685c0", "读到的值是 2，ENOENT"),
            ("线程乙", "0x7fa68c0675c0", "读到的值是 21，EISDIR"))
  for (k, (name, addr, val)) in th.enumerate() {
    let x = k * 4.6
    rect((x, 2.55), (x + 4.2, 3.7), radius: 0.08, stroke: 0.9pt + accent,
      fill: accent.lighten(93%))
    content((x + 2.1, 3.48), small(text(fill: accent, name)))
    content((x + 2.1, 3.1), small[`&errno` = #addr])
    content((x + 2.1, 2.76), small[#val])
  }
  content((0, 2.2), anchor: "west",
    small[甲、乙两个线程同时持有不同的值。如果 `errno` 是一份全局变量，后失败的那一次就会把先失败的盖掉])

  // 三条使用规则
  let rules = (
    "先看返回值，确认失败之后再读 errno，中间不要调用别的库函数",
    "成功的调用不保证保持 errno 不变，也没有任何库函数会把它清零",
    "strtol 这类无法用返回值区分出错的函数，调用之前要自己写 errno = 0",
  )
  for (k, r) in rules.enumerate() {
    let y = 1.5 - k * 0.5
    rect((0, y), (13.4, y + 0.42), radius: 0.05, stroke: 0.6pt + ink, fill: grey)
    content((0.15, y + 0.21), anchor: "west", small(r))
  }
})
