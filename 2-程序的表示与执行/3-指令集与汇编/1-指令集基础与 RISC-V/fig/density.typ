// 同一个循环体的两种编码，以及整段程序的实测条数与字节数。
#import "common.typ": *
#show: base
#let cell(x, y, w, h, body, new: false) = {
  import draw: *
  rect((x, y), (x + w, y + h), radius: 0.08,
    stroke: 0.8pt + (if new { accent } else { ink }),
    fill: if new { accent.lighten(88%) } else { grey })
  content((x + w / 2, y + h / 2), align(center, mono(body)))
}
#canvas(length: 1cm, {
  import draw: *
  // 循环体的一轮，方块的宽度按字节数画
  content((0, 6.2), anchor: "west", small[循环体的一轮，方块的宽度按它占的字节数画])
  let u = 0.5                                   // 一个字节画这么宽
  content((0, 5.65), anchor: "west", small[tCISC])
  let a = ((5, "addx"), (4, "dbnz"))
  let bx = 1.6
  for (n, name) in a {
    cell(bx, 5.35, n * u, 0.6, name, new: true)
    content((bx + n * u / 2, 5.2), anchor: "north", small[#n 字节])
    bx += n * u
  }
  content((bx + 0.3, 5.65), anchor: "west", small[共 9 字节])
  content((0, 4.4), anchor: "west", small[RISC-V])
  let b = ("lw", "add", "addi", "addi", "bne")
  for (i, name) in b.enumerate() { cell(1.6 + i * 4 * u, 4.1, 4 * u, 0.6, name) }
  content((1.6 + 10 * u, 3.95), anchor: "north", small[每条都是 4 字节])
  content((1.6 + 20 * u + 0.3, 4.4), anchor: "west", small[共 20 字节])

  // 实测表
  let col = (0, 3.6, 5.6, 7.6, 10.0, 13.4)
  let head = ([写法], [静态指令], [静态字节], [动态指令], [动态取指字节])
  let rows = (
    ([tCISC，自增寻址], [8], [27], [26], [81]),
    ([tCISC，基址加变址加偏移], [7], [26], [25], [107]),
    ([RISC-V 子集，手写], [11], [44], [55], [220]),
    ([RISC-V 子集，可压缩的八条改成 16 位], [11], [28], [55], []),
  )
  let y0 = 3.4
  for (j, h) in head.enumerate() {
    content((col.at(j) + 0.15, y0), anchor: "west", small(strong(h)))
  }
  line((0, y0 - 0.25), (13.4, y0 - 0.25), stroke: 0.6pt + ink)
  for (i, r) in rows.enumerate() {
    let y = y0 - 0.55 - i * 0.5
    let c = if i == 3 { accent } else { ink }
    for (j, v) in r.enumerate() {
      content((col.at(j) + 0.15, y), anchor: "west", text(fill: c, small(v)))
    }
  }
  content((0, 0.75), anchor: "north-west", small[
    一条带复杂寻址的指令少发了几条指令，也少取了几个字节，代价是它在实现里要展开成八个动作；])
  content((0, 0.35), anchor: "north-west", small[
    而定长编码的那一版加上 16 位的压缩形式之后，静态体积 28 字节已经与变长的 27 字节相当。])
})
