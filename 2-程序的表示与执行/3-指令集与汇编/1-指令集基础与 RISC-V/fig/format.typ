// RV32I 的四种核心格式与两个立即数变体，以及立即数是怎样从指令里拼出来的。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 10.0
  let row(y, label, specs, note) = {
    fields(draw, 1.5, y, w, 0.55, specs, bits: false)
    content((1.35, y + 0.275), anchor: "east", small(label))
    content((1.5 + w + 0.2, y + 0.275), anchor: "west", small(note))
  }
  content((1.5, 5.75), anchor: "west", small[四种核心格式])
  row(5.0, [R 型], ((7, [funct7]), (5, [rs2]), (5, [rs1]), (3, [funct3]), (5, [rd]), (7, [操作码])),
    [寄存器间的运算])
  row(4.3, [I 型], ((12, [imm\[11:0\]], true), (5, [rs1]), (3, [funct3]), (5, [rd]), (7, [操作码])),
    [带立即数的运算与加载])
  row(3.6, [S 型], ((7, [imm\[11:5\]], true), (5, [rs2]), (5, [rs1]), (3, [funct3]),
    (5, [imm\[4:0\]], true), (7, [操作码])), [存储])
  row(2.9, [U 型], ((20, [imm\[31:12\]], true), (5, [rd]), (7, [操作码])), [lui 与 auipc])
  content((1.5, 2.45), anchor: "west", small[两个只在立即数上不同的变体])
  row(1.7, [B 型], ((7, [imm\[12|10:5\]], true), (5, [rs2]), (5, [rs1]), (3, [funct3]),
    (5, [imm\[4:1|11\]], true), (7, [操作码])), [条件分支])
  row(1.0, [J 型], ((20, [imm\[20|10:1|11|19:12\]], true), (5, [rd]), (7, [操作码])), [jal])
  content((0, 0.55), anchor: "north-west", box(width: 14.0cm, small[
    三个寄存器字段在所有格式里都在同一个位置，译码时不必先判断格式就能把它们接到寄存器堆上；
    代价由立即数承担，S 型被拆成两段，B 型与 J 型还把各位打乱了次序。打乱的次序是算过的，每个立即数位
    的来源尽量少，而符号位永远取自指令的第 31 位，符号扩展于是可以与译码同时进行。]))
})
