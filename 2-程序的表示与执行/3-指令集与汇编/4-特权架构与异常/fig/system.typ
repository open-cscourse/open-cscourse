// 本小节用到的几条系统指令的编码，以及 CSR 地址这 12 位内部的划分。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x0 = 2.2
  let w = 10.5
  let h = 0.6
  let label(y, body) = content((x0 - 0.15, y + h / 2), anchor: "east", align(right, small(body)))
  let note(y, body) = content((x0, y - 0.15), anchor: "north-west", small(body))

  fields(draw, x0, 4.8, w, h, ((12, [CSR 地址], true), (5, [rs1]), (3, [funct3], true),
    (5, [rd]), (7, [1110011])))
  label(4.8, [读改写 CSR])
  note(4.8, [funct3 取 1、2、3 依次是 csrrw、csrrs 与 csrrc；rs1 为 x0 时后两条只读不写])

  fields(draw, x0, 3.3, w, h, ((12, [funct12], true), (5, [00000]), (3, [000]),
    (5, [00000]), (7, [1110011])))
  label(3.3, [ecall、ebreak\ 与 mret])
  note(3.3, [整条指令的编码是固定的，funct12 依次取 0x000、0x001 与 0x302])

  fields(draw, x0, 1.8, w, h, ((4, [fm]), (4, [pred], true), (4, [succ], true), (5, [rs1]),
    (3, [000]), (5, [rd]), (7, [0001111])))
  label(1.8, [fence])
  note(1.8, [pred 与 succ 各用四位列出屏障两侧要约束的访存类型，操作码与前三条不同])

  fields(draw, x0, 0.3, 8.0, h, ((2, [读写权限], true), (2, [最低特权级], true), (8, [编号])))
  label(0.3, [CSR 地址的\ 12 位])
  note(0.3, [最高两位是 11 的地址只读，写它就是一条非法指令；接着两位给出能够访问它的最低特权级，\
    00 是用户、01 是监管、11 是机器])
})
