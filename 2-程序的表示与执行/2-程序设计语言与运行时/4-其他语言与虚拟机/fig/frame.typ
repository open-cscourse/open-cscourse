// 第 1 步：一次 call 在栈上留下什么。蓝色是这一步新加的四个字。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.4
  let w = 2.0
  let x = 1.7
  stack(draw, x, 0, w, h,
    ("arg 0", "返回地址", "调用者的 LCL", "调用者的 ARG", "调用者的 THIS",
     "local 0", "local 1", "（表达式用的栈）"),
    hit: (1, 2, 3, 4),
    labels: ([#mono("ARG") 指这里], "", "", "", "", [#mono("LCL") 指这里], "", [#mono("SP") 指这里]))
  // 左边的花括号标出帧的两部分
  line((x - 0.12, h), (x - 0.35, h), (x - 0.35, 5 * h), (x - 0.12, 5 * h),
    stroke: 0.8pt + accent)
  content((x - 0.45, 3 * h), anchor: "east", small(text(fill: accent)[调用序列\ 压进的\ 4 个字]))
  line((x - 0.12, 5 * h), (x - 0.35, 5 * h), (x - 0.35, 7 * h), (x - 0.12, 7 * h),
    stroke: 0.8pt + ink)
  content((x - 0.45, 6 * h), anchor: "east", small[#mono("function f 2")\ 压进的\ 两个零])
  content((x + w / 2, 8 * h + 0.2), anchor: "south", small[栈往高地址长])
})
