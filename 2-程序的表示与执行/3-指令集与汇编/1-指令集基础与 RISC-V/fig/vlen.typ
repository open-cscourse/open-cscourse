// 指令长度编码在最低的几位上，以及 16 位压缩形式省下的是哪些位。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 5.6), anchor: "west", small[指令有多长，看最低的几位就知道])
  let row(y, bits, note, new) = {
    rect((0, y), (4.6, y + 0.55), radius: 0.08,
      stroke: 0.8pt + (if new { accent } else { ink }),
      fill: if new { accent.lighten(88%) } else { grey })
    content((2.3, y + 0.275), align(center, mono(bits)))
    content((4.8, y + 0.275), anchor: "west", small(note))
  }
  row(4.8, "xxxxxxxxxxxxxxaa", [16 位的压缩指令，aa 不等于 11], true)
  row(4.1, "xxxxxxxxxxxbbb11", [32 位的指令，bbb 不等于 111], false)
  row(3.4, "xxxxxxxxxx011111", [48 位，规范为它留了编码但还没有定稿], false)
  content((0, 3.1), anchor: "north-west", box(width: 13.6cm, small[
    指令按 16 位一节小端存放，长度信息就在最低地址的那一节里，取指部件只看几位就知道该取多长。
    基础指令集全部是 32 位定长的，取不取压缩扩展由实现决定，所以定长译码的简单与变长编码的密度
    不必二选一。全零的那个字与全一的那个字都被规定成非法指令，好让跳进空白内存的程序尽早出错。]))

  content((0, 1.85), anchor: "west", small[一条 16 位的加载指令])
  fields(draw, 2.8, 1.5, 7.0, 0.55,
    ((3, [funct3]), (3, [imm]), (3, [rs1′], true), (2, [imm]), (3, [rd′], true), (2, [操作码])),
    bits: false)
  content((10.0, 1.775), anchor: "west", small[寄存器字段只有三位，编号限定在 x8 到 x15])
  content((0, 1.15), anchor: "north-west", box(width: 13.6cm, small[
    本小节那段数组求和的程序共 11 条指令，其中 8 条有 16 位的形式，静态体积从 44 字节降到 28 字节；
    把同一段计算改用三位字段编不出来的寄存器，可压缩的只剩 6 条，体积回到 32 字节。规范给出的典型
    数字是一个程序里 50% 到 60% 的指令可以换成压缩形式，总体积减少 25% 到 30%。]))
})
