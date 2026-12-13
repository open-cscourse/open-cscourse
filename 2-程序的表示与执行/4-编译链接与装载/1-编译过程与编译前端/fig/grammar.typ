// 第 2 步：文法的层次就是优先级，递归下降让每条产生式对应一个函数。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  content((0, 4.4), anchor: "north-west", small[*产生式*])
  content((0, 3.95), anchor: "north-west", raw("expr  := add (比较运算符 add)?\nadd   := mul (('+'|'-') mul)*\nmul   := unary (('*'|'/'|'%') unary)*\nunary := '-' unary | primary\nprimary := 整数 | 变量 | 调用 | '(' expr ')'"))
  content((6.6, 4.4), anchor: "north-west", small[*分析函数*])
  content((6.6, 3.95), anchor: "north-west", raw("parse_expr()\nparse_add()\nparse_mul()\nparse_unary()\nparse_primary()"))
  for i in range(5) {
    line((6.1, 3.72 - i * 0.29), (6.5, 3.72 - i * 0.29), stroke: 0.8pt + accent, mark: ar)
  }
  line((-0.15, 3.75), (-0.15, 2.6), stroke: 0.9pt + accent, mark: ar)
  content((-0.3, 3.2), anchor: "east", tiny[结\ 合\ 得\ 越\ 紧])
  content((0, 2.1), anchor: "north-west", small[
    越靠下的产生式结合得越紧，于是乘除先于加减；同一层写成循环而不是右递归，于是左结合。])
})
