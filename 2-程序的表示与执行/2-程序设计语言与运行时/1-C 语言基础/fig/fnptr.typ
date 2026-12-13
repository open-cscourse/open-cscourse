// 第 4 步：容器只认一组函数指针，键是什么类型由这组指针说了算。
// 间接调用的条数由 ../code/test.py 从 ../code/w4.c 的反汇编里数出来。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 中间的容器
  rect((4.1, 1.75), (7.9, 4.6), stroke: 0.9pt + ink, fill: white)
  content((4.25, 4.48), anchor: "north-west", mono("struct map"))
  for (k, l) in (("ops", "一组函数指针"), ("n", "表里有几项"), ("tab[]", "指向各个表项")).enumerate() {
    rect((4.3, 3.9 - k * 0.5), (5.6, 4.3 - k * 0.5), stroke: 0.7pt + ink, fill: grey)
    content((4.95, 4.1 - k * 0.5), mono(l.at(0)))
    content((5.75, 4.1 - k * 0.5), anchor: "west", small(l.at(1)))
  }
  content((4.25, 2.65), anchor: "north-west",
    small[查表的代码只写一遍，\ 不认识键的类型])

  // 两个实例
  let inst(x, y, title, rows, c) = {
    rect((x, y), (x + 3.4, y + 1.75), stroke: 0.9pt + c, fill: c.lighten(94%))
    content((x + 0.15, y + 1.63), anchor: "north-west", mono(text(fill: c, title)))
    for (k, r) in rows.enumerate() {
      content((x + 0.25, y + 1.18 - k * 0.36), anchor: "west", mono(text(fill: c, r)))
    }
  }
  inst(9.2, 3.2, "str_ops", ("str_len", "str_hash", "str_equal", "str_show"), accent)
  inst(9.2, 1.0, "i32_ops", ("i32_len", "str_hash", "str_equal", "i32_show"), accent)
  line((7.9, 4.1), (9.15, 4.5), stroke: 0.9pt + accent, mark: arrow(accent))
  line((7.9, 3.95), (9.15, 2.3), stroke: 0.9pt + accent, mark: arrow(accent))
  content((8.3, 3.0), anchor: "west", small(text(fill: accent)[换一组\ 指针]))

  // 左边：调用方
  content((0, 4.3), anchor: "west", small[字符串键\ #mono("\"the\"")])
  content((0, 2.5), anchor: "west", small[整数键\ 单词长度 #mono("3")])
  line((1.3, 4.3), (4.05, 3.6), stroke: 0.8pt + ink, mark: arrow(ink))
  line((1.3, 2.5), (4.05, 3.2), stroke: 0.8pt + ink, mark: arrow(ink))

  content((0, 0.6), anchor: "north-west", small[
    代价是三次间接调用：反汇编里正好留下 #mono("call *(%rax)")、#mono("call *0x8(%rax)")、#mono("call *0x10(%rax)")，\
    哈希函数也因此没能内联进来。换成按名字直接调用，这三条都不见了，FNV 的那个乘数出现在循环里。])
})
