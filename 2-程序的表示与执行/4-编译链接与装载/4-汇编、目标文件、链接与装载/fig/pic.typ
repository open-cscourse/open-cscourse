// 同一个函数，编成位置无关代码之后访问外部全局变量多了一次访存。
// 两段反汇编取自 ../code/build/pic_no.o 与 ../code/build/pic_yes.o。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  // 左：不要求位置无关
  content((3.0, 4.5), anchor: "south", small[`-fno-pic` 时地址在链接时写死])
  unit(draw, (0, 3.6), (2.6, 4.2), small[`mov 0x0(%rip),%eax`])
  unit(draw, (4.2, 3.6), (6.0, 4.2), small[`counter`])
  line((2.6, 3.9), (4.2, 3.9), stroke: 1pt + ink, mark: ar)
  content((3.4, 3.95), anchor: "south", small[一次访存])
  content((3.0, 3.3), anchor: "north",
    small[重定位类型 `R_X86_64_PC32`，\ 代码里直接存着到变量的距离])

  // 右：位置无关
  content((10.6, 4.5), anchor: "south", small[`-fPIC` 时地址放进全局偏移表])
  unit(draw, (7.0, 3.6), (9.5, 4.2), small[`mov 0x0(%rip),%rdx`], new: true)
  unit(draw, (10.3, 3.6), (11.6, 4.2), small[GOT 项], new: true)
  unit(draw, (12.5, 3.6), (14.0, 4.2), small[`counter`])
  line((9.5, 3.9), (10.3, 3.9), stroke: 1pt + accent, mark: ab)
  line((11.6, 3.9), (12.5, 3.9), stroke: 1pt + accent, mark: ab)
  content((9.9, 3.95), anchor: "south", small(text(fill: accent)[取地址]))
  content((12.05, 3.95), anchor: "south", small(text(fill: accent)[再访问]))
  content((10.6, 3.3), anchor: "north",
    small[重定位类型 `R_X86_64_REX_GOTPCRELX`，\ 多一条 `mov (%rdx),%eax`，多一次访存。\ 把符号声明成 `hidden` 之后又退回左边那种])
})
