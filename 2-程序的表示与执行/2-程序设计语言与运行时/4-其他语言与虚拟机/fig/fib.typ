// 递归时栈怎样伸缩：每进一层多一帧，返回时整帧撤销。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.34
  let w = 1.45
  let names = ("fib(20)", "fib(19)", "fib(18)", "…", "fib(2)", "fib(1)")
  for (k, n) in names.enumerate() {
    let y = k * (h + 0.06)
    unit(draw, (0, y), (w, y + h), small(mono(n)), new: k == names.len() - 1)
    if k < names.len() - 1 {
      content((w + 0.12, y + h / 2), anchor: "west", small[5 个字])
    } else {
      content((w + 0.12, y + h / 2), anchor: "west",
        small(text(fill: accent)[第 20 层，栈最深用到 103 个字]))
    }
  }
  line((-0.15, 0), (-0.15, names.len() * (h + 0.06)), stroke: 0.8pt + ink, mark: arrow(ink))
  content((-0.3, names.len() * (h + 0.06) / 2), anchor: "east", small[栈\ 往上\ 长])
})
