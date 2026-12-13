// 第 3 步：退出状态字的编码，以及子进程从结束到被回收的三段时间。
// 六个状态字由 ../code/p3.c 的 status 模式实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 状态字的两种编码
  content((0, 5.5), anchor: "west", small[`_exit(42)` 取回 `0x2a00`：])
  fields(draw, 4.2, 5.3, 5.0, 0.45, ((8, [退出码的最低八位], true), (8, [全零], false)))
  content((9.5, 5.5), anchor: "west", small[`WIFEXITED` 真，`WEXITSTATUS` 为 42])

  content((0, 4.2), anchor: "west", small[`SIGSEGV` 终止取回 `0x000b`：])
  fields(draw, 4.2, 4.0, 5.0, 0.45,
    ((8, [全零], false), (1, [核心], true), (7, [信号编号], true)))
  content((9.5, 4.2), anchor: "west", small[`WIFSIGNALED` 真，`WTERMSIG` 为 11])

  content((0, 3.45), anchor: "west", small[
    `_exit(258)` 取回 `0x0200` 而 `WEXITSTATUS` 为 2，`_exit(-1)` 取回 `0xff00` 而它为 255：只有最低八位过得来。])

  // 时间线：一个子进程从结束到被回收
  let y = 1.95
  line((0.6, y), (12.4, y), stroke: 0.8pt + ink, mark: arrow(ink))
  rect((0.6, y), (4.0, y + 0.45), radius: 0.03, stroke: 0.7pt + ink, fill: grey)
  content((2.3, y + 0.22), small[子进程在跑])
  rect((4.0, y), (8.2, y + 0.45), radius: 0.03, stroke: 0.8pt + warn, fill: warn.lighten(90%))
  content((6.1, y + 0.22), small(text(fill: warn)[僵尸：只剩进程号、退出状态与资源统计]))
  rect((8.2, y), (12.0, y + 0.45), radius: 0.03, stroke: 0.7pt + ink, fill: white)
  content((10.1, y + 0.22), small[`/proc/<pid>` 整个消失])
  line((4.0, y + 0.8), (4.0, y + 0.5), stroke: 0.8pt + ink, mark: arrow(ink))
  content((4.0, y + 0.85), anchor: "south", small[子进程 `_exit(3)`，地址空间与打开的文件都已释放])
  line((8.2, y - 0.5), (8.2, y - 0.05), stroke: 0.8pt + accent, mark: arrow(accent))
  content((8.2, y - 0.6), anchor: "north", small(text(fill: accent)[父进程 `waitpid` 取走退出码 3]))

  // 孤儿
  content((0, 0.6), anchor: "west", small[
    反过来父进程先死：孙子进程报出的父进程号从 1875082 变成 1，它被 1 号进程收养，而 1 号进程不停地 `wait`。])
  content((0, 0.15), anchor: "west", small[
    手册页还留了一个口子：收养它的也可能是最近那个用 `prctl` 把自己登记成子收割者的祖先。])
})
