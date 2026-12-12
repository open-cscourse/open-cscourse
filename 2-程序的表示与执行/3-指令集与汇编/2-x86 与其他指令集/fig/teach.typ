// 四套为教学裁剪出来的指令集，各自把指令字切成什么样。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 9.2
  let title(y, t) = content((0, y), anchor: "west", small(t))

  title(6.75, [MIPS 的 R 型，32 位定长，三个寄存器字段各 5 位])
  fields(draw, 0.0, 6.0, w, 0.5,
    ((6, [操作码]), (5, [rs]), (5, [rt]), (5, [rd]), (5, [移位量]), (6, [功能码])),
    bits: false)
  content((w + 0.3, 6.25), anchor: "west", small[32 个通用寄存器])

  title(5.25, [LC-3 的加法，16 位定长，三个寄存器字段各 3 位])
  fields(draw, 0.0, 4.5, w * 0.5, 0.5,
    ((4, [操作码]), (3, [DR]), (3, [SR1]), (1, [0]), (2, [00]), (3, [SR2])),
    bits: false)
  content((w * 0.5 + 0.3, 4.75), anchor: "west", small[8 个通用寄存器])

  title(3.75, [Y86-64 的 irmovq，变长，整条指令 1、2、9 或 10 字节])
  let seg = ((1.9, [icode ifun], [1 字节]), (1.5, [rA rB], [1 字节]),
             (4.4, [立即数], [8 字节]))
  let x = 0.0
  for (sw, a, b) in seg {
    rect((x, 3.0), (x + sw, 3.5), radius: 0.07, stroke: 0.9pt + ink, fill: grey)
    content((x + sw / 2, 3.25), align(center, small(a)))
    content((x + sw / 2, 2.9), anchor: "north", align(center, small(b)))
    x += sw
  }
  content((x + 0.3, 3.25), anchor: "west", small[寄存器号 4 位，另有一个值表示这一格不用])

  title(2.0, [Hack 的两种指令，16 位定长])
  fields(draw, 0.0, 1.25, w * 0.5, 0.5, ((1, [0]), (15, [地址或常数])), bits: false)
  content((w * 0.5 + 0.3, 1.5), anchor: "west", small[装常数])
  fields(draw, 0.0, 0.6, w * 0.5, 0.5,
    ((3, [111]), (1, [a]), (6, [算什么]), (3, [存哪里]), (3, [跳不跳])), bits: false)
  content((w * 0.5 + 0.3, 0.85), anchor: "west", small[做运算])

  content((0, 0.25), anchor: "north-west", box(width: 13.4cm, small[
    四套指令集都是为了讲清某一件事而裁出来的。MIPS 把定长、三地址与加载存储架构摆在明面上；
    LC-3 把指令字压到 16 位，为的是一门课里从门电路一路搭到它的数据通路；
    Y86-64 故意保留 x86 的变长编码与条件码，好让学生在它上面亲手搭出五级流水线；
    Hack 只有两种指令、两个寄存器，连访存都要拆成两条，为的是整台机器能从与非门搭起来。
    图中 MIPS 一行按 32 位画，LC-3 与 Hack 按 16 位画，Y86-64 那一行只按字段排，不按字节数的比例。]))
})
