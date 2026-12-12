// 机器级只有一件事可做：有条件地改写 PC。条件从哪里来，又有哪几种用法。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：条件码的产生与三种读法
  content((0, 5.5), anchor: "west", small[一条比较指令按差写下四个标志位])
  unit(draw, (0, 4.6), (3.4, 5.15), mono("cmp %edx,%eax"))
  unit(draw, (0, 3.9), (3.4, 4.45), mono("test %esi,%esi"))
  for (k, f) in ("CF", "ZF", "SF", "OF").enumerate() {
    let x = 3.9 + k * 0.72
    unit(draw, (x, 4.25), (x + 0.62, 4.8), small(f), new: true)
  }
  line((3.45, 4.52), (3.85, 4.52), mark: arrow(accent), stroke: 0.9pt + accent)
  content((6.9, 4.52), anchor: "west", small[四个标志位])

  content((0, 3.3), anchor: "west", small[读这四个位的办法有三种，都不必改写条件本身])
  let use = (
    (mono("jne 标号"), [条件成立就改写 PC，循环的回跳就是它]),
    (mono("setg %al"), [把条件写成 0 或 1，留在寄存器里接着算]),
    (mono("cmovs %eax,%esi"), [条件成立才做一次传送，两条路都算，不产生分支]),
  )
  for (k, (code, note)) in use.enumerate() {
    let y = 2.6 - k * 0.6
    unit(draw, (0, y), (3.4, y + 0.5), mono(code), new: k == 2)
    content((3.6, y + 0.25), anchor: "west", small(note))
  }

  // 右：跳转表
  content((0, 0.5), anchor: "west", small[七个激活函数编号连着，于是 `switch` 编成一张跳转表])
  unit(draw, (0, -0.4), (3.0, 0.15), mono("cmp $0x6,%edi"))
  content((3.2, -0.12), anchor: "west", small[一次无符号比较同时挡住负数与越界])
  unit(draw, (0, -1.1), (3.0, -0.55), mono("ja 默认分支"))
  for k in range(7) {
    let x = 4.6 + k * 0.78
    unit(draw, (x, -1.1), (x + 0.7, -0.55), small[#k], new: true)
  }
  content((10.3, -0.82), anchor: "west", small[表里七项，\ 每项四字节])
  line((3.05, -0.82), (4.55, -0.82), mark: arrow(ink), stroke: 0.8pt + ink)
  unit(draw, (0, -1.95), (3.0, -1.4), mono("jmp *%rax"))
  line((4.6, -1.15), (4.6, -1.67), stroke: 0.8pt + accent)
  line((4.6, -1.67), (3.15, -1.67), mark: arrow(accent), stroke: 0.8pt + accent)
  content((5.0, -1.67), anchor: "west",
    small[取出表项，加上表首地址，跳过去，哪一个 case 走的都是同样这七条])
})
