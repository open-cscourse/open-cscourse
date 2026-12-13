// 同一个函数抛出异常时：析构函数照样被调用，手写的 free 却被跳过。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.42
  let w = 2.5
  let col(x, title, rows, leak) = {
    content((x + w / 2, 3.1), align(center, small(title)))
    for (k, r) in rows.enumerate() {
      let y = 2.5 - k * (h + 0.12)
      unit(draw, (x, y), (x + w, y + h), small(mono(r.at(0))),
        new: r.at(1) == 1, bad: r.at(1) == 2)
      if k + 1 < rows.len() {
        line((x + w / 2, y), (x + w / 2, y - 0.12), stroke: 0.6pt + ink, mark: arrow(ink))
      }
    }
    content((x + w / 2, 2.5 - rows.len() * (h + 0.12) - 0.05), anchor: "north",
      small(text(fill: if leak { warn } else { accent }, if leak { "实测漏掉 1 块" } else { "实测一块不漏" })))
  }
  col(0, [RAII：释放写在析构函数里],
    (("Buffer b(1024);", 1), ("throw", 2), ("~Buffer() 释放", 1), ("异常继续上抛", 0)), false)
  col(3.4, [手写：释放写在正常路径上],
    (("malloc(1024)", 0), ("throw", 2), ("free() 被跳过", 2), ("异常继续上抛", 0)), true)
})
