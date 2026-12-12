// 递归调用是不是函数做的最后一件事，决定了栈会不会一层层长下去。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：递归调用之后还有事要做，每一层都得留着自己的栈帧
  content((0, 4.8), anchor: "west", small[`cell(deep_down(v, n - 1))`：递归回来还要算本层])
  for k in range(4) {
    let y = 3.9 - k * 0.62
    unit(draw, (0.9, y), (4.3, y + 0.56), small[第 #k 层的栈帧，16 字节])
    if k < 3 {
      line((0.75, y + 0.56), (0.75, y + 0.06), mark: arrow(ink), stroke: 0.7pt + ink)
    }
  }
  content((2.6, 1.45), align(center, small[每一层都要等下一层返回]))
  content((0, 0.9), anchor: "north-west", box(width: 5.4cm, small[
    递归一百万层要 16 MB 栈，而栈的上限实测是 8 MiB，于是进程被信号打死。]))

  // 右：递归调用就是最后一件事，编译器把它变成跳转
  content((7.0, 4.8), anchor: "west", small[`deep_up(cell(v), n - 1)`：递归就是最后一件事])
  unit(draw, (7.9, 3.9), (11.3, 4.46), small[同一个栈帧反复用], new: true)
  line((11.6, 4.18), (12.2, 4.18), stroke: 0.9pt + accent)
  line((12.2, 4.18), (12.2, 3.5), stroke: 0.9pt + accent)
  line((12.2, 3.5), (7.6, 3.5), stroke: 0.9pt + accent)
  line((7.6, 3.5), (7.6, 4.18), mark: arrow(accent), stroke: 0.9pt + accent)
  content((9.6, 3.35), anchor: "north", small[`call` 换成了 `jmp`])
  content((7.0, 0.9), anchor: "north-west", box(width: 5.9cm, small[
    实测栈指针在一百万层里一个字节也没有长，指令还少了四成。]))
})
