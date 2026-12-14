// 一段用户提供的程序进内核要走的四步，以及验证器要把哪几件事钉死。
// 蓝色是装载时一次性做完的事，红色是不做这几步就会出的事。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let box4 = (
    ("写出来", "受限指令集：几个寄存器、一块只读的上下文、一组许可的调用"),
    ("装进内核", "一次系统调用把程序交给内核，内核不信任它"),
    ("验证", "静态走遍所有路径，证明它会停、不会越界"),
    ("编译并挂上", "译成本机指令，挂到某个挂载点上，每次事件执行一遍"),
  )
  for (i, b) in box4.enumerate() {
    let x = i * 2.9
    unit(draw, (x, 1.5), (x + 2.6, 2.5), align(center, small(strong(b.at(0)))), new: i >= 2)
    content((x + 1.3, 1.4), anchor: "north", box(width: 2.7cm, align(center, tiny(b.at(1)))))
    if i < 3 { line((x + 2.6, 2.0), (x + 2.9, 2.0), stroke: 0.9pt + accent, mark: arrow(accent)) }
  }
  // 验证器的五条规则
  content((0, 0.0), anchor: "north-west", small[验证器钉死的几件事（本机 `code/vm.c` 各写了一条）])
  let rules = (
    ("程序非空且以返回结尾", "否则执行会掉出程序末尾"),
    ("跳转偏移无符号且落在程序内", "于是控制流图无环，执行步数不超过指令条数"),
    ("定长访问的偏移装载时就能查", "超出上下文长度直接拒掉"),
    ("变址访问只能在运行时查", "偏移由数据决定，静态只能证明“检查没被绕过”"),
    ("寄存器用前必须赋过值", "否则读到的是内核留在那里的值"),
  )
  for (i, r) in rules.enumerate() {
    let y = -0.45 - i * 0.62
    unit(draw, (0.1, y - 0.48), (5.6, y), small(r.at(0)), new: true)
    content((5.8, y - 0.24), anchor: "west", tiny(text(fill: warn, r.at(1))))
  }
})
