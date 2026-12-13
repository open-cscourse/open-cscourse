// 同一个程序里的毛病各由哪一个阶段逮住。三类错误的例子都来自 ../code/ 下的测试。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let col(x, title, items, new: false) = {
    rect((x, 0.6), (x + 3.9, 3.3), radius: 0.1,
      stroke: 1pt + if new { accent } else { ink }, fill: if new { accent.lighten(92%) } else { grey })
    content((x + 1.95, 3.05), small(strong(title)))
    let y = 2.55
    for it in items {
      content((x + 0.2, y), anchor: "west", tiny(it))
      y = y - 0.45
    }
  }
  col(0.0, [词法分析], (
    [`var x@: int;`], [无法识别的字符 `@`], [只看得见单个字符]))
  col(4.2, [语法分析], (
    [`return 1 + ;`], [期待一个表达式], [只看得见结构]))
  col(8.4, [语义分析], (
    [`n = total + 1;`], [未声明的变量 `total`], [要查符号表与类型]), new: true)
  for x in (3.9, 8.1) {
    line((x, 1.95), (x + 0.3, 1.95), stroke: 1pt + accent, mark: arrow(accent))
  }
  content((0, 0.4), anchor: "north-west", small[
    越往右看得越多：前一阶段过得去的程序，后一阶段仍然可能逮住它。])
})
