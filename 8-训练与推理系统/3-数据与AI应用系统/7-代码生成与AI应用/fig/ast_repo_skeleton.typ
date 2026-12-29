#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 4.1), (5.3, 6.3), [
    待编辑焦点文件 \
    #small[调用 `QuotaLedger`] \
    #small[与 `format_cost`]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (0.0, 0.9), (5.3, 3.1), [
    跨目录仓库源码 \
    #small[`billing.py` 与 `metrics.py`]
  ], stroke_c: c_gry, fill_c: bg_gry)

  card(draw, (6.2, 2.5), (11.6, 4.7), [
    AST 符号解析与骨架压缩 \
    #small[按引用排序，折叠实现体]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (12.5, 4.1), (17.9, 6.3), [
    AST 类型签名骨架 \
    #small[23 词元集齐跨文件契约]
  ], stroke_c: c_grn, fill_c: bg_grn)

  card(draw, (12.5, 0.9), (17.9, 3.1), [
    朴素全文拼接截断 \
    #small[36 词元耗尽，漏掉后文接口]
  ], stroke_c: c_org, fill_c: bg_org)

  line((5.3, 5.2), (5.75, 5.2), (5.75, 4.0), (6.2, 4.0), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((5.3, 2.0), (5.75, 2.0), (5.75, 3.2), (6.2, 3.2), stroke: 1.0pt + c_gry, mark: arrow(c_gry))
  line((11.6, 4.0), (12.05, 4.0), (12.05, 5.2), (12.5, 5.2), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  line((5.3, 1.5), (12.5, 1.5), stroke: (paint: c_org, thickness: 0.95pt, dash: "dashed"), mark: arrow(c_org))
  content((8.9, 1.0), small(text(fill: c_org)[直接按字数滑动截断]))
})
