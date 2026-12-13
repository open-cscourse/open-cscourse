// 第 5 步：Linux 只有任务这一种东西，进程与线程的区别全在克隆时共享了哪几个结构。
// 蓝色的连线表示两个任务指向同一个结构，灰色表示各指各的副本。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ([地址空间 `mm`], [`CLONE_VM`]),
    ([描述符表 `files`], [`CLONE_FILES`]),
    ([工作目录 `fs`], [`CLONE_FS`]),
    ([信号处理 `sighand`], [`CLONE_SIGHAND`]),
    ([线程组 `tgid`], [`CLONE_THREAD`]),
  )
  for i in range(5) {
    let y = 3.3 - i * 0.62
    unit(draw, (2.9, y), (7.3, y + 0.5), none, bg: white)
    content((3.05, y + 0.25), anchor: "west", small(rows.at(i).at(0)))
    content((7.15, y + 0.25), anchor: "east", small(rows.at(i).at(1)))
  }
  unit(draw, (0.0, 1.55), (1.6, 2.55), small[任务 A\ `task_struct`], bg: white)
  unit(draw, (8.6, 1.55), (10.2, 2.55), small[任务 B\ `task_struct`], bg: white)
  for i in range(5) {
    let y = 3.3 - i * 0.62 + 0.25
    line((1.6, 2.05), (2.85, y), stroke: (paint: luma(150), thickness: 0.6pt))
    line((8.6, 2.05), (7.35, y), stroke: 0.9pt + accent, mark: arrow(accent))
  }
  content((5.1, 3.95), anchor: "south", small[
    创建线程时这五个标志全给，两个任务指向同一套结构；`fork` 一个也不给，各得一份副本])
})
