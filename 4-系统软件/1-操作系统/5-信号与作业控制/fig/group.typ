// 第 5 步：会话、进程组与控制终端。一个会话关联一个控制终端，终端记着谁是前台进程组；
// 终端上的 Ctrl-C 只落到前台那一组，后台那一组去读终端反而会被 SIGTTIN 停住。
// 图里的信号号与结局由 ../code/s5.c 在伪终端上实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 会话这个大框
  rect((0.3, 1.05), (9.0, 4.6), radius: 0.15, stroke: (dash: "dashed", paint: ink, thickness: 0.8pt))
  content((0.45, 4.45), anchor: "north-west", small[会话（session），号码是首进程的 pid])
  unit(draw, (0.7, 3.4), (2.9, 4.0), tiny[会话首进程\ 也就是 shell])
  // 前台进程组
  rect((3.5, 2.7), (6.1, 4.05), radius: 0.12, stroke: 1pt + accent, fill: accent.lighten(94%))
  content((4.8, 3.9), tiny(text(fill: accent)[*前台进程组*]))
  unit(draw, (3.7, 2.85), (4.7, 3.55), tiny[成员], new: true)
  unit(draw, (4.9, 2.85), (5.9, 3.55), tiny[成员], new: true)
  // 后台进程组
  rect((6.5, 2.7), (8.7, 4.05), radius: 0.12, stroke: 1pt + ink, fill: grey)
  content((7.6, 3.9), tiny[*后台进程组*])
  unit(draw, (6.7, 2.85), (8.5, 3.55), tiny[成员])
  // 控制终端
  unit(draw, (10.2, 2.7), (13.6, 4.0),
    tiny[*控制终端*\ \ 记着当前的前台进程组号\ `tcgetpgrp` 读，`tcsetpgrp` 写], new: true)
  line((9.0, 3.35), (10.2, 3.35), stroke: 0.9pt + accent, mark: both(accent))
  content((9.6, 3.45), anchor: "south", tiny(text(fill: accent)[关联]))
  // Ctrl-C 的去向
  line((11.0, 2.7), (11.0, 2.15), (4.8, 2.15), (4.8, 2.7), stroke: 1pt + accent, mark: arrow(accent))
  content((8.0, 2.07), anchor: "north", tiny(text(fill: accent)[
    键入 Ctrl-C，终端把 SIGINT 送给前台进程组的每一个成员，实测它们被 2 号信号终止]))
  // 后台读终端
  line((7.6, 2.7), (7.6, 1.5), (12.4, 1.5), (12.4, 2.7), stroke: 1pt + warn, mark: arrow(warn))
  content((10.0, 1.42), anchor: "north", tiny(text(fill: warn)[
    后台进程组去读终端，实测被 21 号信号 SIGTTIN 停住]))
  content((0.3, 1.0), anchor: "north-west", box(width: 13.3cm, small[
    `kill` 的第一个参数取负数时，信号送给这个进程组的全部成员，`killpg` 是它的另一个名字。
    会话首进程退出时，内核给前台进程组送 SIGHUP，这就是终端一关程序就跟着结束的由来。]))
})
