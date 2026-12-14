// 第 4 步：本机的互斥量是两段式的。蓝色的快路径全在用户态，只有灰色的慢路径才进内核。
// 系统调用次数由 ../code/m4.c 用 ptrace 数出来。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 三个状态
  content((0, 4.5), anchor: "north-west", small[锁变量的三个状态])
  let st = ([0 没人持有], [1 有人持有，\ 没人在等], [2 有人持有，\ 还有人在睡])
  for i in range(3) {
    unit(draw, (i * 1.95, 3.3), (i * 1.95 + 1.6, 4.0), tiny(st.at(i)), new: i < 2)
    if i < 2 {
      line((i * 1.95 + 1.6, 3.78), ((i + 1) * 1.95, 3.78), stroke: 0.8pt + ink, mark: arrow(ink))
      line(((i + 1) * 1.95, 3.52), (i * 1.95 + 1.6, 3.52), stroke: 0.8pt + ink, mark: arrow(ink))
    }
  }
  content((0, 3.1), anchor: "north-west", tiny[
    加锁时把 0 换成 1；换不成就改成 2 再去睡。解锁时把值换成 0，换回来的是 2 才叫人。])

  // 快路径与慢路径
  let y = 1.85
  content((0, 2.75), anchor: "north-west", small[一次加解锁走哪条路])
  unit(draw, (0, y - 0.3), (2.6, y + 0.3), tiny[一条比较并交换], new: true)
  unit(draw, (3.3, y - 0.3), (5.6, y + 0.3), tiny[成功，直接进临界区], new: true)
  line((2.6, y + 0.12), (3.3, y + 0.12), stroke: 0.9pt + accent, mark: arrow(accent))
  line((2.6, y - 0.12), (3.3, y - 0.75), stroke: 0.9pt + ink, mark: arrow(ink))
  unit(draw, (3.3, y - 1.35), (5.6, y - 0.75), tiny[失败，`futex` 进内核睡])
  content((5.9, y + 0.12), anchor: "west", tiny(text(fill: accent)[快路径：无争用时走这里，一次系统调用也不发生]))
  content((5.9, y - 1.05), anchor: "west", tiny[慢路径：只有真的抢不到才走这里])

  content((0, 0.35), anchor: "north-west", note(12.5)[
    实测一条线程做十万次加解锁，整个进程只发出 2 次 `futex` 系统调用，而且那 2 次来自线程的创建与汇合；
    换成两条线程争用同一把锁、各做一千次，`futex` 调用涨到一千四百到两千六百次。])
})
