// 第 2 步：处理函数调不可重入的函数会坏成什么样。上半部分是 strtok 那一份静态游标
// 被处理函数挪走，下半部分是 stdio 的缓冲与处理函数的 write 走的两条不同通路。
// 两个结果都由 ../code/s2.c 实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上半：strtok 的静态游标
  content((0, 5.5), anchor: "north-west", small[*一份静态状态，两个流程抢*])
  unit(draw, (0, 4.4), (3.0, 5.1), tiny[主流程\ `strtok("a b c d e")`])
  unit(draw, (4.6, 4.4), (7.6, 5.1), tiny[处理函数\ `strtok("X Y")`], bad: true)
  unit(draw, (2.1, 3.1), (5.5, 3.9), tiny[libc 里的那一个游标\ 指向下一个词的位置])
  line((1.5, 4.4), (2.6, 3.9), stroke: 0.8pt + ink, mark: arrow(ink))
  line((6.1, 4.4), (5.0, 3.9), stroke: 0.9pt + warn, mark: arrow(warn))
  content((6.9, 3.5), anchor: "west", tiny(text(fill: warn)[处理函数把游标\ 挪到了 "X Y" 的末尾]))
  content((0, 2.9), anchor: "north-west", box(width: 7.6cm, tiny[
    主流程本来要遍历五个词，实测只拿到第一个就以为遍历完了，后四个凭空消失。]))
  // 下半：两条输出通路
  content((8.9, 5.5), anchor: "north-west", small[*两条输出通路，顺序对不上*])
  unit(draw, (8.9, 4.4), (11.1, 5.1), tiny[主流程\ `printf("[main]")`])
  unit(draw, (8.9, 3.2), (11.1, 3.9), tiny[处理函数\ `write(1, …)`], new: true)
  unit(draw, (11.9, 4.4), (13.8, 5.1), tiny[stdio 缓冲区])
  line((11.1, 4.75), (11.9, 4.75), stroke: 0.8pt + ink, mark: arrow(ink))
  line((12.85, 4.4), (12.85, 2.5), stroke: 0.8pt + ink, mark: arrow(ink))
  content((12.95, 3.5), anchor: "west", tiny[缓冲满或\ `fflush` 时才写])
  unit(draw, (11.9, 1.8), (13.8, 2.5), tiny[描述符 1])
  line((11.1, 3.55), (11.9, 2.3), stroke: 0.9pt + accent, mark: arrow(accent))
  content((8.9, 3.0), anchor: "north-west", box(width: 2.6cm, tiny(text(fill: accent)[
    绕过缓冲，抢先落到输出上])))
})
