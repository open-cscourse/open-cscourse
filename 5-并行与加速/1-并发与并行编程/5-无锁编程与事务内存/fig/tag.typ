// 第 2 步的修法：栈顶由指针和一个计数一起构成，用一条双字比较并交换整体替换。
// 蓝色是新加进来的计数字段。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 上：栈顶的 16 个字节
  content((0, 2.9), anchor: "west", small[栈顶占 16 个字节，指针和计数一起换])
  unit(draw, (0, 2.1), (2.4, 2.6), tiny[指针，8 字节])
  unit(draw, (2.4, 2.1), (4.4, 2.6), tiny[计数，8 字节], new: true)
  content((4.7, 2.35), anchor: "west", tiny[每成功一次就加一，`cmpxchg16b` 一次比较这 16 个字节])

  // 下：同一个 ABA 时序在带计数时的结果
  let row(y, label, ptr, tagv, col) = {
    content((-0.15, y + 0.22), anchor: "east", tiny(label))
    unit(draw, (0, y), (1.3, y + 0.45), tiny(ptr), bg: white, w: 0.6pt)
    unit(draw, (1.3, y), (2.3, y + 0.45), tiny(tagv), bg: col.lighten(80%), w: 0.6pt)
  }
  content((0, 1.5), anchor: "west", small[同样的时序，计数已经走掉了三格])
  row(0.85, [T0 读到的], [A], [7], accent)
  row(0.25, [T1 弹两个压一个之后], [A], [10], accent)
  content((2.6, 0.55), anchor: "west",
    tiny(text(fill: accent.darken(20%))[比较并交换拿 (A, 7) 去比 (A, 10)，失败，T0 重来一遍]))
  content((-1.2, -0.3), anchor: "north-west", note(13.0)[
    计数有多长就有多少次才绕回来：64 位的计数在每秒一亿次的更新下要走上几千年，
    而把计数挤进指针高位的做法只有十几位，绕回来是几分钟的事。])
})
