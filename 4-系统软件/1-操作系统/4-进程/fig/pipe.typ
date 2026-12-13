// 第 5 步：管道的两端与内核里的缓冲区。容量、阻塞点与关闭规则都由 ../code/p5.c 实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 两个进程
  unit(draw, (0, 2.9), (2.4, 4.3), align(center, small[前一段 `seq`\ 描述符 1 → 写端]))
  unit(draw, (9.8, 2.9), (12.2, 4.3), align(center, small[后一段 `grep`\ 描述符 0 → 读端]), new: true)
  // 管道
  rect((3.4, 2.6), (8.8, 4.6), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(95%))
  content((6.1, 4.38), small(text(fill: accent)[内核里的管道：16 个页面，共 65536 字节]))
  for k in range(16) {
    rect((3.7 + k * 0.3, 3.4), (3.7 + k * 0.3 + 0.26, 3.9),
      stroke: 0.4pt + accent, fill: accent.lighten(72%))
  }
  content((6.1, 3.1), small[写满之后写的那一头自己停下来，读的那一头空了也停下来])
  line((2.4, 3.65), (3.4, 3.65), stroke: 1pt + ink, mark: arrow(ink))
  line((8.8, 3.65), (9.8, 3.65), stroke: 1pt + accent, mark: arrow(accent))

  // 引用计数
  content((2.6, 2.45), anchor: "north-west", small[写端副本：`seq` 一份])
  content((9.6, 2.45), anchor: "north-east", small[读端副本：`grep` 一份])

  // 忘记关的那一份
  rect((3.4, 0.9), (8.8, 1.6), radius: 0.08, stroke: 0.9pt + warn, fill: warn.lighten(94%))
  content((6.1, 1.25), small(text(fill: warn)[shell 自己手里那一份写端副本忘了关]))
  line((6.1, 1.6), (6.1, 2.55), stroke: 0.9pt + warn, mark: arrow(warn))
  content((9.0, 1.25), anchor: "west", box(width: 3.6cm, small(text(fill: warn)[
    只要还有一份写端没关，读端的 `read` 就一直等，永远读不到文件结束])))

  content((0, 0.4), anchor: "west", small[
    实测：非阻塞地一字节一字节灌，灌进 65536 个之后 `errno` 是 `EAGAIN`；写端第一次卡住时已写进 69632 字节。])
  content((0, -0.05), anchor: "west", small[
    写端全部关闭后 `poll` 报 `POLLHUP` 而 `read` 返回 0；读端全部关闭后再写，写的那个进程被 13 号信号终止。])
  content((0, -0.5), anchor: "west", small[
    `PIPE_BUF` 本机是 4096：POSIX 规定不超过它的写必须原子落下，更长的写可能与别人的写交错。])
})
