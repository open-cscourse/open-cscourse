// 寄存器被约定分成两半，这是一份双向的合同。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 4.6), anchor: "west",
    small[十六个通用寄存器被 System V AMD64 ABI 分成两半])
  // 左：属于调用者
  content((0, 3.9), anchor: "west", small[被调用者保存，调用前后保证一致])
  let saved = ("rbx", "rbp", "r12", "r13", "r14", "r15", "rsp")
  for (k, r) in saved.enumerate() {
    let x = 0.1 + calc.rem(k, 4) * 1.35
    let y = 3.0 - calc.quo(k, 4) * 0.6
    unit(draw, (x, y), (x + 1.2, y + 0.5), mono(r), new: true)
  }
  // 右：属于被调用的函数
  content((6.6, 3.9), anchor: "west", small[调用者保存，过一次调用就不作数])
  let scratch = ("rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10", "r11")
  for (k, r) in scratch.enumerate() {
    let x = 6.7 + calc.rem(k, 5) * 1.35
    let y = 3.0 - calc.quo(k, 5) * 0.6
    unit(draw, (x, y), (x + 1.2, y + 0.5), mono(r))
  }
  content((0, 1.9), anchor: "north-west", box(width: 5.9cm, small[
    被调用的函数要用它们，就得先存起来、返回前恢复。调用者可以放心把值留在里面。]))
  content((6.6, 1.9), anchor: "north-west", box(width: 6.4cm, small[
    被调用的函数想怎么用就怎么用。调用者还要用的值必须自己先存好。]))

  // 实测：在 %rbx 里放一个记号，看它过一次调用还在不在
  content((0, 0.7), anchor: "west", small[实测：在 `%rbx` 里放一个记号，调用一次再看它还在不在])
  let probe(y, name, val, good) = {
    content((2.5, y + 0.24), anchor: "east", small(name))
    rect((2.7, y), (6.9, y + 0.48), radius: 0.05,
      stroke: 0.8pt + (if good { accent } else { warn }),
      fill: if good { accent.lighten(88%) } else { rgb("#fde8e8") })
    content((4.8, y + 0.24), align(center, mono(val)))
  }
  probe(-0.1, [存了再用的那一版], "0x1234567812345678", true)
  probe(-0.75, [不存就用的那一版], "0x0", false)
  content((7.1, 0.14), anchor: "west", small[记号完好])
  content((7.1, -0.51), anchor: "west", small[记号没了，调用者的值凭空消失])
})
