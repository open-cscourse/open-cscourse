// 预处理：宏替换是文本替换，实参替换进去几次就求值几次。数字由 ../code/macro.c 实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  unit(draw, (0, 3.0), (3.6, 3.7), raw("square(next())"))
  unit(draw, (0, 1.3), (3.6, 2.0), raw("SQUARE(next())"), new: true)
  line((3.6, 3.35), (4.4, 3.35), stroke: 1pt + accent, mark: ar)
  line((3.6, 1.65), (4.4, 1.65), stroke: 1pt + accent, mark: ar)
  content((4.1, 3.45), anchor: "south", tiny[传参])
  content((4.1, 1.75), anchor: "south", tiny(text(fill: accent)[展开]))
  unit(draw, (4.4, 3.0), (8.6, 3.7), raw("x = next(); return x * x;"))
  unit(draw, (4.4, 1.3), (8.6, 2.0), raw("((next()) * (next()))"), new: true)
  content((8.8, 3.35), anchor: "west", small[`next` 调用一次\ 结果是 1])
  content((8.8, 1.65), anchor: "west", small(text(fill: warn)[`next` 调用两次\ 结果是 1 × 2]))
  content((0, 0.9), anchor: "north-west", small[
    函数的实参先求值一次再传进去；宏的实参是一段文本，替换进去几次就求值几次。])
})
