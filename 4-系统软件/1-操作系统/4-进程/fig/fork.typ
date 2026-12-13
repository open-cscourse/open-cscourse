// 第 1 步：fork 复制了什么。地址空间与描述符表各一份，打开文件描述只有一个。
// 文件内容与字节数由 ../code/p1.c 的 fd 模式测得。
#import "common.typ": *
#show: base
#let fdtable(draw, x, y, title, c, mark3) = {
  import draw: *
  rect((x, y), (x + 2.5, y + 1.9), radius: 0.08, stroke: 0.9pt + c, fill: c.lighten(94%))
  content((x + 1.25, y + 1.72), small(text(fill: c, title)))
  for (k, nm) in ("0 标准输入", "1 标准输出", "2 标准错误", "3 a.txt").enumerate() {
    let yy = y + 1.25 - k * 0.35
    rect((x + 0.15, yy), (x + 2.35, yy + 0.3), radius: 0.03,
      stroke: 0.5pt + if k == 3 and mark3 { c } else { ink }, fill: white)
    content((x + 0.28, yy + 0.15), anchor: "west", small(nm))
  }
}
#canvas(length: 1cm, {
  import draw: *
  // 父进程
  unit(draw, (0, 4.1), (2.3, 5.4), small[父进程的\ 地址空间])
  fdtable(draw, 2.9, 3.9, [父进程 描述符表], ink, true)
  // 子进程
  unit(draw, (0, 1.2), (2.3, 2.5), small[子进程的\ 地址空间], new: true)
  fdtable(draw, 2.9, 1.0, [子进程 描述符表], accent, true)
  line((1.15, 4.1), (1.15, 2.5), stroke: 1pt + accent, mark: arrow(accent))
  content((1.25, 3.3), anchor: "west", small(text(fill: accent)[整份复制]))

  // 共用的打开文件描述
  rect((6.4, 2.6), (9.6, 3.9), radius: 0.08, stroke: 1pt + accent, fill: accent.lighten(88%))
  content((8.0, 3.25), align(center, small[打开文件描述\ 标志 `O_WRONLY`\ 偏移量 一个]))
  line((5.4, 4.08), (6.4, 3.5), stroke: 0.9pt + ink, mark: arrow(ink))
  line((5.4, 1.18), (6.4, 2.9), stroke: 0.9pt + accent, mark: arrow(accent))
  // 文件
  unit(draw, (10.3, 2.85), (12.4, 3.65), small[文件 a.txt])
  line((9.6, 3.25), (10.3, 3.25), stroke: 0.9pt + ink, mark: arrow(ink))

  // fork 的两次返回
  content((0, 5.9), anchor: "west", small[
    一次调用两次返回：父进程得到 1873830，子进程得到 0，两边的 `global` 都从 1 变成 2，地址也一样。])

  // 实测结果
  content((0, 0.45), anchor: "west", small[
    子进程先写 `Hello`，父进程再写 `World`：文件里是 `HelloWorld` 共 10 字节，偏移被推了两次。])
  content((0, 0.0), anchor: "west", small(text(fill: warn)[
    换成两边在 `fork` 之后各自 `open`，就是两个打开文件描述各有偏移，文件里只剩 `World` 共 5 字节。]))
})
