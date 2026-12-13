// 同一个程序的两种运行时环境：宿主环境与独立环境。蓝色是本小节讲过的那一层。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 5.6
  let col(x, title, rows) = {
    content((x + w / 2, 4.85), align(center, small(title)))
    for (k, (label, new)) in rows.enumerate() {
      let y = 3.9 - k * 0.72
      rect((x, y), (x + w, y + 0.62), radius: 0.06,
        stroke: 0.8pt + (if new { accent } else { ink }),
        fill: if new { accent.lighten(90%) } else { grey })
      content((x + w / 2, y + 0.31), align(center, small(text(fill: if new { accent } else { ink },
        label))))
    }
  }
  col(0, [宿主环境：操作系统之上的普通程序], (
    ("应用程序，入口是 main", false),
    ("libc：crt1.o、stdio、errno、setjmp", true),
    ("系统调用 write、exit_group", false),
    ("操作系统内核", false),
  ))
  col(7.4, [独立环境：没有操作系统的裸机程序], (
    ("应用程序，入口由实现定义", false),
    ("自制运行时：启动代码加 klib", true),
    ("抽象机器 API：putch、halt、heap", false),
    ("处理器与外设", false),
  ))
  // 中间的对应关系
  for k in range(4) {
    let y = 4.21 - k * 0.72
    line((5.6, y), (7.4, y), stroke: (paint: luma(150), thickness: 0.6pt, dash: "dotted"))
  }
  content((6.5, 4.85), small[对应])

  content((6.5, 0.65), box(width: 13cm, align(center,
    small[只要接口不变，任何一层都可以换掉：用 Linux 的运行时环境实现 Windows 的那一组接口就是 Wine，用它实现裸机的那一组接口就是 AM 的 native 版本])))
  rect((0, -0.35), (13.0, 0.25), radius: 0.06, stroke: 0.8pt + warn, fill: warn.lighten(94%))
  content((6.5, -0.05), small(text(fill: warn)[编译器自己也向运行时环境要东西：目标机器没有乘除法指令时，
    `a * b` 会被编译成对 libgcc 中 `__mulsi3` 的调用]))
})
