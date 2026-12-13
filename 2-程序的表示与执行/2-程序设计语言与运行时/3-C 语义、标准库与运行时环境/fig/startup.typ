// 第 6 步：命令行与环境变量怎么交到程序手里，退出状态怎么交出去。蓝色是实测到的部分。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 初始栈：地址从下往上increase
  let cells = (
    ("argc = 2", true),
    ("argv[0]、argv[1]", true),
    ("空指针", false),
    ("envp[0] … envp[43]", true),
    ("空指针", false),
    ("辅助向量，内核留给动态链接器的信息", false),
    ("字符串区：程序名、各个参数、各条 \"名字=值\"", true),
  )
  let x = 1.5
  let w = 6.6
  for (k, (label, new)) in cells.enumerate() {
    let y = 0.5 + k * 0.52
    rect((x, y), (x + w, y + 0.44), radius: 0.04,
      stroke: 0.7pt + (if new { accent } else { ink }),
      fill: if new { accent.lighten(90%) } else { grey })
    content((x + w / 2, y + 0.22), small(text(fill: if new { accent } else { ink }, label)))
  }
  line((x - 0.35, 0.5), (x - 0.35, 4.3), stroke: 0.7pt + ink, mark: arrow(ink))
  content((x - 0.45, 2.4), anchor: "east", small[地址\ 增大])
  content((x + w / 2, 4.3), anchor: "south",
    small[`execve` 按 System V ABI 搭好的初始栈])
  // 实测的几个量
  content((x + w + 0.3, 1.02), anchor: "west",
    small(text(fill: accent)[实测 `envp` 比 `argv` 高 3 项，正是 `argc + 1`]))
  content((x + w + 0.3, 2.06), anchor: "west",
    small(text(fill: accent)[实测 `envp == environ`，共 44 项]))
  content((x + w + 0.3, 3.62), anchor: "west",
    small(text(fill: accent)[实测字符串区比 `argv` 数组高 4048 字节]))
  content((x + w + 0.3, 2.85), anchor: "west",
    small[启动代码把这个数组的地址写进\ 全局变量 `environ`，`getenv` 只是遍历它])

  // 退出状态
  content((0, -0.15), anchor: "west", small[程序交出去的状态码，外面用 `waitpid` 收到的是])
  let st = (("exit(0)", "0"), ("exit(2)", "2"), ("exit(300)", "44"), ("exit(-1)", "255"))
  for (k, (a, b)) in st.enumerate() {
    let bx = 0.3 + k * 2.6
    rect((bx, -1.1), (bx + 1.0, -0.6), radius: 0.04, stroke: 0.6pt + ink, fill: grey)
    content((bx + 0.5, -0.85), small(a))
    line((bx + 1.0, -0.85), (bx + 1.3, -0.85), stroke: 0.6pt + accent, mark: arrow(accent))
    rect((bx + 1.3, -1.1), (bx + 2.1, -0.6), radius: 0.04, stroke: 0.7pt + accent,
      fill: accent.lighten(90%))
    content((bx + 1.7, -0.85), small(text(fill: accent, b)))
  }
  content((11.0, -0.85), anchor: "west", small[只有低八位出得去])
})
