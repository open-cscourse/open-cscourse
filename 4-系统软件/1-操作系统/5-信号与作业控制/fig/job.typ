// 第 6 步：小 shell 一轮前台作业的交接，以及一个作业在三种状态之间的迁移。
// 图里每一条迁移都由 ../code/test.py 在伪终端里驱动 ../code/s6.c 实测过。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：一轮前台作业的交接
  content((0, 5.0), anchor: "north-west", small[*启动一个前台作业的七步*])
  let steps = (
    [屏蔽 SIGCHLD，再 `fork`],
    [父子都调 `setpgid`，作业自成一组],
    [父子都调 `tcsetpgrp`，终端归作业],
    [子进程还原屏蔽字与被忽略的动作],
    [父进程登记作业，再 `sigsuspend`],
    [SIGCHLD 处理函数更新作业状态],
    [`tcsetpgrp` 把终端收回 shell],
  )
  for (i, body) in steps.enumerate() {
    let y = 4.3 - i * 0.56
    let fresh = i == 1 or i == 2 or i == 6
    circle((0.25, y), radius: 0.16, fill: if fresh { accent.lighten(80%) } else { grey },
      stroke: 0.7pt + if fresh { accent } else { ink })
    content((0.25, y), tiny[#(i + 1)])
    content((0.52, y), anchor: "west", tiny(body))
    if i < 6 { line((0.25, y - 0.17), (0.25, y - 0.28), stroke: 0.6pt + ink, mark: arrow(ink)) }
  }
  // 右：作业的状态机
  content((7.2, 5.0), anchor: "north-west", small[*一个作业的三种状态*])
  unit(draw, (8.3, 3.7), (10.0, 4.4), tiny[前台运行], new: true)
  unit(draw, (12.2, 3.7), (13.9, 4.4), tiny[后台运行], new: true)
  unit(draw, (10.2, 1.75), (12.0, 2.45), tiny[暂停], bad: true)
  // 前台与后台之间
  line((10.0, 4.22), (12.2, 4.22), stroke: 0.9pt + ink, mark: arrow(ink))
  content((11.1, 4.3), anchor: "south", tiny[命令行末尾的 `&`])
  line((12.2, 3.95), (10.0, 3.95), stroke: 0.9pt + accent, mark: arrow(accent))
  content((11.1, 3.87), anchor: "north", tiny(text(fill: accent)[`fg`：SIGCONT\ 加 `tcsetpgrp`]))
  // 前台到暂停
  line((9.4, 3.7), (10.5, 2.45), stroke: 0.9pt + warn, mark: arrow(warn))
  content((9.3, 3.25), anchor: "east", tiny(text(fill: warn)[Ctrl-Z\ 送 SIGTSTP 20]))
  line((8.7, 2.1), (8.7, 3.7), stroke: 0.9pt + accent, mark: arrow(accent))
  line((10.2, 2.1), (8.7, 2.1), stroke: 0.9pt + accent)
  content((8.6, 2.1), anchor: "north-east", tiny(text(fill: accent)[`fg`]))
  // 后台到暂停
  line((12.9, 3.7), (11.8, 2.45), stroke: 0.9pt + warn, mark: arrow(warn))
  content((13.0, 3.25), anchor: "west", tiny(text(fill: warn)[后台读终端\ 送 SIGTTIN 21]))
  line((13.6, 2.1), (13.6, 3.7), stroke: 0.9pt + accent, mark: arrow(accent))
  line((12.0, 2.1), (13.6, 2.1), stroke: 0.9pt + accent)
  content((13.7, 2.1), anchor: "north-west", tiny(text(fill: accent)[`bg`]))
  content((8.0, 1.5), anchor: "north-west", box(width: 6.2cm, tiny[
    Ctrl-C 与 Ctrl-Z 由终端直接送给前台进程组，shell 自己把这两种忽略掉，
    因此它既不会被打断也不会被停住。]))
  content((0, 0.5), anchor: "north-west", box(width: 13.6cm, small[
    第 2 步的 `tcsetpgrp` 父子都要调一次：只在父进程里调，子进程可能已经 `execvp` 过去了；
    只在子进程里调，父进程可能已经往下走到等待。两边都调，谁先跑都得到同一个结果。]))
})
