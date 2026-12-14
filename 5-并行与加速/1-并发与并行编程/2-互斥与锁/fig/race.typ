// 第 0 步：一次自增在机器上是读、改、写三条指令，两条线程的三步交错起来就丢掉一次更新。
// 红色是被覆盖掉的那次写。丢更新的比例由 ../code/m0.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：一次自增编译出来的三条指令
  content((0, 4.25), anchor: "north-west", small[`cnt++` 在本机上编译成的三条指令])
  let code = (
    [`mov cnt(%rip),%rax`], [读出当前值],
    [`add $1,%rax`], [在寄存器里加一],
    [`mov %rax,cnt(%rip)`], [写回去],
  )
  for i in range(3) {
    unit(draw, (0, 3.4 - i * 0.62), (3.0, 3.9 - i * 0.62), tiny(code.at(i * 2)),
      new: i != 1)
    content((3.15, 3.65 - i * 0.62), anchor: "west", tiny(code.at(i * 2 + 1)))
  }
  content((0, 1.85), anchor: "north-west", small[
    读与写之间隔着一条指令，\
    这期间别的线程可以把 `cnt` 改掉。])

  // 右：两条线程的交错
  let col = (6.6, 8.8)
  for (i, name) in (([线程 1], [线程 2])).enumerate() {
    content((col.at(i) + 0.85, 4.3), anchor: "south", small(name))
    line((col.at(i) + 0.85, 4.2), (col.at(i) + 0.85, -0.1), stroke: 0.5pt + luma(200))
  }
  let step(c, y, body, bad: false) = {
    unit(draw, (col.at(c), y), (col.at(c) + 1.7, y + 0.45), tiny(body), bad: bad,
      new: not bad)
  }
  step(0, 3.6, [读到 `cnt` 是 7])
  step(1, 3.0, [读到 `cnt` 也是 7])
  step(0, 2.4, [算出 8])
  step(1, 1.8, [算出 8])
  step(0, 1.2, [写回 8])
  step(1, 0.6, [写回 8])
  line((11.0, 3.8), (11.0, 0.8), stroke: 0.9pt + ink, mark: arrow(ink))
  content((11.1, 2.3), anchor: "west", tiny[时间])
  rect((col.at(1) - 0.1, 0.5), (col.at(1) + 1.8, 1.15), stroke: 1pt + warn, radius: 0.12)
  content((col.at(1) - 0.25, 0.82), anchor: "east", text(size: 6pt, fill: warn)[
    这一写把线程 1\ 的结果盖掉了])
  content((0, -0.5), anchor: "north-west", small[
    四条线程各加一百万次，`cnt` 本该是 4000000，实测只有 1540221，丢掉了 61.5%。])
})
