// 图 1：POSIX 进程生命周期与 fork-exec-waitpid 状态机。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 顶部父进程外壳节点
  unit(draw, (0.3, 4.35), (3.6, 5.45),
    [*父进程（Shell）*\ #tiny[`pid=2`, `pgid=2`]],
    new: true, w: 0.9pt)

  // 主状态链：READY -> RUNNING -> ZOMBIE -> REAPED
  unit(draw, (4.4, 4.35), (6.9, 5.45),
    [*`READY`*\ #tiny[就绪队列]],
    bg: white, c: ink, w: 0.85pt)

  unit(draw, (7.8, 4.35), (10.5, 5.45),
    [*`RUNNING`*\ #tiny[执行用户程序]],
    new: true, w: 0.9pt)

  unit(draw, (11.5, 4.35), (14.2, 5.45),
    [*`ZOMBIE`*\ #tiny[保留退出码]],
    bg: warn.lighten(92%), c: warn, w: 0.9pt)

  // 下排：STOPPED 与 REAPED
  unit(draw, (7.8, 1.35), (10.5, 2.45),
    [*`STOPPED`*\ #tiny[作业已挂起]],
    bg: grey.lighten(30%), c: ink, w: 0.85pt)

  unit(draw, (11.5, 1.35), (14.2, 2.45),
    [*`REAPED`*\ #tiny[PCB 槽位释放]],
    bg: ok.lighten(90%), c: ok, w: 0.9pt)

  // 左下：终端前景进程组路由说明框
  unit(draw, (0.3, 1.25), (6.9, 2.75),
    [*前台进程组信号路由（`fg_pgid`）*\ #tiny[`Ctrl-C` 发 `SIGINT`，`Ctrl-Z` 发 `SIGTSTP`\ 后台进程组不接收终端按键信号]],
    bg: grey.lighten(45%), c: accent, w: 0.8pt)

  // 转换箭头
  line((3.6, 4.90), (4.4, 4.90), stroke: 0.85pt + accent, mark: arrow(accent))
  content((4.0, 5.72), anchor: "center", tiny[`fork()`])

  line((6.9, 4.90), (7.8, 4.90), stroke: 0.85pt + accent, mark: arrow(accent))
  content((7.35, 5.72), anchor: "center", tiny[`exec()`])

  line((10.5, 4.90), (11.5, 4.90), stroke: 0.85pt + warn, mark: arrow(warn))
  content((11.0, 5.72), anchor: "center", tiny[`exit()` / `SIGINT`])

  // RUNNING <-> STOPPED
  line((8.75, 4.35), (8.75, 2.45), stroke: 0.85pt + ink, mark: arrow(ink))
  content((7.65, 3.40), anchor: "center", tiny[`SIGTSTP`])
  line((9.55, 2.45), (9.55, 4.35), stroke: 0.85pt + ok, mark: arrow(ok))
  content((10.45, 3.40), anchor: "center", tiny[`SIGCONT`])

  // ZOMBIE -> REAPED
  line((12.85, 4.35), (12.85, 2.45), stroke: 0.9pt + ok, mark: arrow(ok))
  content((13.95, 3.40), anchor: "center", tiny[`waitpid()`])

  // SIGCHLD 回调虚线（ZOMBIE -> Shell）
  line((12.85, 5.45), (12.85, 6.20), (1.95, 6.20), (1.95, 5.45),
    stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  content((7.4, 6.48), anchor: "center", text(fill: warn, size: 7.4pt)[内核向父进程递送 `SIGCHLD`，触发非阻塞回收])

  // 底注
  content((7.25, 0.52), anchor: "center",
    small[孤儿进程过继给 PID 1；及时调用 `waitpid(-1, WNOHANG)` 可杜绝僵尸槽位泄漏])
})
