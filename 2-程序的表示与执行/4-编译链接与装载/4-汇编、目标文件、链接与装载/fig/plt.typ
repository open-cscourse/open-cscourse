// 延迟绑定：第一次调用之前 GOT 里放的是 PLT 里下一条指令的地址，
// 第一次调用把控制交给动态链接器，它把真实地址写回 GOT，此后不再经过它。
// 地址取自 ../code/build/dynprog，由 ../code/test.py 核对。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  // 左边：调用方与 PLT
  unit(draw, (0, 4.6), (2.6, 5.2), small[`call 401040`])
  content((1.3, 5.25), anchor: "south", small[程序里的调用])
  unit(draw, (3.4, 4.6), (7.0, 5.2), small[`401040: jmp *0x404008(%rip)`])
  unit(draw, (3.4, 3.8), (7.0, 4.4), small[`401046: push $1`])
  unit(draw, (3.4, 3.0), (7.0, 3.6), small[`40104b: jmp 401020`])
  content((5.2, 5.25), anchor: "south", small[`scale@plt`])
  line((2.6, 4.9), (3.4, 4.9), stroke: 1pt + ink, mark: ar)

  // 中间：GOT 项
  unit(draw, (8.0, 4.6), (11.0, 5.2), small[`0x404008` 这一项], new: true)
  content((9.5, 5.25), anchor: "south", small[全局偏移表])
  line((7.0, 4.9), (8.0, 4.9), stroke: 1pt + ink, mark: ar)

  // 两种状态
  content((8.0, 4.1), anchor: "west", small(text(fill: warn)[第一次调用前是 `0x401046`，\ 也就是下面那条 `push`]))
  content((8.0, 2.9), anchor: "west", small(text(fill: accent)[第一次调用后换成 `scale` 在\ `libvec.so` 里的真实地址]))
  line((7.9, 4.0), (7.2, 4.0), (7.2, 4.1), stroke: 0.9pt + warn, mark: arrow(warn))

  // 动态链接器
  unit(draw, (3.4, 1.8), (7.0, 2.4), small[`401020` 是公共桩，跳进动态链接器])
  line((5.2, 3.0), (5.2, 2.4), stroke: 1pt + ink, mark: ar)
  unit(draw, (8.2, 1.2), (12.4, 1.8), small[`ld-linux.so` 按序号 1 查出 `scale` 的\ 地址，写回 GOT，再跳过去], new: true)
  line((7.0, 2.1), (10.3, 2.1), (10.3, 1.8), stroke: 1pt + ink, mark: ar)
  line((12.5, 1.8), (12.9, 1.8), (12.9, 4.9), (11.0, 4.9), stroke: 1pt + accent, mark: ab)
  content((6.2, 0.75), anchor: "west",
    small[`LD_BIND_NOW=1` 时这条路一次也不走，所有 GOT 项在第一条指令之前就填好了])
})
