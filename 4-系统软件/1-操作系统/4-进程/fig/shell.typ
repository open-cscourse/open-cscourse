// 第 4 步：小 shell 执行 cat < a.txt > b.txt 时描述符表的四个时刻。
// 蓝色是子进程在 fork 之后、execve 之前改掉的两项，父进程那一张表没有动。
#import "common.typ": *
#show: base
#let tbl(draw, x, y, title, rows, c) = {
  import draw: *
  rect((x, y), (x + 2.8, y + 1.75), radius: 0.08, stroke: 0.9pt + c, fill: c.lighten(95%))
  content((x + 1.4, y + 1.56), small(text(fill: c, title)))
  for (k, (nm, hot)) in rows.enumerate() {
    let yy = y + 1.1 - k * 0.36
    rect((x + 0.12, yy), (x + 2.68, yy + 0.31), radius: 0.03,
      stroke: 0.5pt + if hot { accent } else { ink },
      fill: if hot { accent.lighten(82%) } else { white })
    content((x + 0.26, yy + 0.155), anchor: "west", small(nm))
  }
}
#canvas(length: 1cm, {
  import draw: *
  let y = 2.0
  let term = ((("0 → 终端"), false), (("1 → 终端"), false), (("2 → 终端"), false))
  tbl(draw, 0.0, y, [shell 自己], term, ink)
  tbl(draw, 3.4, y, [`fork` 之后的子进程], term, ink)
  tbl(draw, 6.7, y, [子进程改完描述符], (("0 → a.txt", true), ("1 → b.txt", true),
    ("2 → 终端", false)), accent)
  tbl(draw, 10.0, y, [`execve` 之后的 `cat`], (("0 → a.txt", true), ("1 → b.txt", true),
    ("2 → 终端", false)), accent)
  for (x, nm) in ((3.05, [`fork`]), (6.35, [`dup2`]), (9.65, [`execve`])) {
    line((x, y + 0.85), (x + 0.25, y + 0.85), stroke: 1pt + accent, mark: arrow(accent))
    content((x + 0.125, y + 1.95), anchor: "south", small(text(fill: accent, nm)))
  }
  // shell 的那一张表自始至终不动
  line((1.4, y), (1.4, 1.5), (11.4, 1.5), (11.4, y), stroke: 0.7pt + ink)
  content((6.4, 1.42), anchor: "north", small[这期间 shell 自己那张表一个字节也没有动，所以它的输出还在终端上])

  content((0, 0.9), anchor: "west", small[
    `dup2(fd, 1)` 让 1 号描述符指向 `fd` 指向的那个打开文件描述，1 本来开着就先关掉它。])
  content((0, 0.45), anchor: "west", small[
    `execve` 不碰描述符表，所以 `cat` 照常从 0 读、往 1 写，它根本不知道自己被重定向了。])
  content((0, 0.0), anchor: "west", small[
    父进程最后 `waitpid` 等它结束，取回的退出码就是那条命令的退出码，实测 `ls /nonexistent` 给出 2。])
})
