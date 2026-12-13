// 第 5 步的收尾：shell 把 cat t.txt | grep 7 | wc -l 接成三个进程两条管道。
// 蓝色是每一段子进程在 execve 之前改掉的描述符，红色是必须关掉的那几份副本。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let proc(x, nm, din, dout) = {
    rect((x, 2.0), (x + 2.6, 3.4), radius: 0.08, stroke: 0.9pt + ink, fill: grey)
    content((x + 1.3, 3.05), small(nm))
    content((x + 1.3, 2.68), small(text(fill: accent, din)))
    content((x + 1.3, 2.34), small(text(fill: accent, dout)))
  }
  proc(0.0, [`cat t.txt`], [0 → 终端], [1 → 管道 A 写端])
  proc(4.6, [`grep 7`], [0 → 管道 A 读端], [1 → 管道 B 写端])
  proc(9.2, [`wc -l`], [0 → 管道 B 读端], [1 → 终端])
  for (x, nm) in ((2.6, [管道 A]), (7.2, [管道 B])) {
    rect((x + 0.25, 2.45), (x + 1.75, 2.95), radius: 0.06,
      stroke: 0.9pt + accent, fill: accent.lighten(88%))
    content((x + 1.0, 2.7), small(text(fill: accent, nm)))
    line((x, 2.7), (x + 0.25, 2.7), stroke: 0.9pt + accent, mark: arrow(accent))
    line((x + 1.75, 2.7), (x + 2.0, 2.7), stroke: 0.9pt + accent, mark: arrow(accent))
  }
  // shell 自己
  rect((4.6, 0.5), (7.2, 1.3), radius: 0.08, stroke: 0.9pt + warn, fill: warn.lighten(94%))
  content((5.9, 0.9), small(text(fill: warn)[shell 自己]))
  for x in (3.6, 8.2) {
    line((5.9, 1.3), (x, 2.4), stroke: 0.7pt + warn, mark: arrow(warn))
  }
  content((7.4, 0.9), anchor: "west", box(width: 5.4cm, small(text(fill: warn)[
    shell 每 `pipe` 一次就拿到两端，`fork` 完必须把自己手里的副本关掉，否则读端等不到文件结束])))
  content((0, -0.1), anchor: "west", small[
    实测 `cat t.txt | grep 7 | wc -l` 在 1 到 100 上输出 19；shell 等三段都结束，取最后一段的退出状态。])
  content((0, -0.55), anchor: "west", small[
    `seq 1 1000000 | head -3` 只打三行就结束，因为 `head` 退出之后前一段再写就挨了 `SIGPIPE`。])
})
