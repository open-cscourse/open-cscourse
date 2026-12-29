#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 4.4), (5.2, 6.4), [
    候选差异补丁生成 \
    #small[输出 `SEARCH` 与 `REPLACE` 块]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (6.2, 4.4), (11.6, 6.4), [
    唯一锚点精确核验 \
    #small[原文件匹配恰好 1 次方落盘]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (12.6, 4.4), (17.8, 6.4), [
    无网限额隔离沙箱 \
    #small[编译检查与全量回归单测]
  ], stroke_c: c_grn, fill_c: bg_grn)

  card(draw, (12.6, 0.8), (17.8, 2.8), [
    全量回归通过合入 \
    #small[复现与存量测试零破损]
  ], stroke_c: c_grn, fill_c: bg_grn)

  card(draw, (3.6, 0.8), (9.8, 2.8), [
    结构化报错诊断截取 \
    #small[提取失败断言与精简异常堆栈]
  ], stroke_c: c_org, fill_c: bg_org)

  line((5.2, 5.4), (6.2, 5.4), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((11.6, 5.4), (12.6, 5.4), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  line((15.6, 4.4), (15.6, 2.8), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  content((16.8, 3.6), small(text(fill: c_grn)[全部通过]))

  line((13.6, 4.4), (13.6, 3.5), (6.7, 3.5), (6.7, 2.8), stroke: 1.0pt + c_org, mark: arrow(c_org))
  content((10.2, 3.88), small(text(fill: c_org)[编译或单测失败]))

  line((3.6, 1.8), (2.2, 1.8), (2.2, 4.4), stroke: 1.0pt + c_org, mark: arrow(c_org))
  content((1.1, 3.1), small(text(fill: c_org)[回注自修]))
})
