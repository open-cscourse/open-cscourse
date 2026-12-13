// 第 1 步：同一句 la sp, stack_top 的两种编法。左边是加了 -no-pie 的，
// 右边是默认的位置无关代码，它要从全局偏移表里取地址，而裸机上没有人填那张表。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：非位置无关
  content((0, 4.6), anchor: "south-west", small[加 `-no-pie`：地址直接算出来])
  unit(draw, (0, 3.5), (5.0, 4.5), align(left, mono[
    auipc sp, 0x2\
    mv    sp, sp
  ]), new: true)
  unit(draw, (0, 2.4), (5.0, 3.2), small[sp = 0x80002000，栈在可写内存里], new: true)
  line((2.5, 3.5), (2.5, 3.2), stroke: 1pt + accent, mark: arrow(accent))
  unit(draw, (0, 1.3), (5.0, 2.1), small[`sd ra, 8(sp)` 压栈成功，程序打印出那一行], new: true)
  line((2.5, 2.4), (2.5, 2.1), stroke: 1pt + accent, mark: arrow(accent))

  // 右：位置无关
  content((5.8, 4.6), anchor: "south-west", small[默认编法：多一次从表里取])
  unit(draw, (5.8, 3.5), (10.8, 4.5), align(left, mono[
    auipc sp, 0x2\
    ld    sp, -54(sp)
  ]), bad: true)
  unit(draw, (5.8, 2.4), (10.8, 3.2), small[表项里是 0，链接器把真值 0x80003000\ 留在一条 `R_RISCV_RELATIVE` 记录里], bad: true)
  line((8.3, 3.5), (8.3, 3.2), stroke: 1pt + warn, mark: arrow(warn))
  unit(draw, (5.8, 1.3), (10.8, 2.1), small[sp = 0，`sd ra, 8(sp)` 写到 −8 处\ 触发存数访问异常，一个字也印不出来], bad: true)
  line((8.3, 2.4), (8.3, 2.1), stroke: 1pt + warn, mark: arrow(warn))
  content((5.4, 0.7), anchor: "north",
    small[裸机上没有动态链接器，也没有加载器，那条重定位记录永远没有人去执行。])
})
