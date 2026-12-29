#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 4.4), (5.0, 6.4), [
    编辑器光标切分 \
    #small[上文 Prefix 与下文 Suffix]
  ], stroke_c: c_gry, fill_c: bg_gry)

  card(draw, (5.9, 4.4), (12.3, 6.4), [
    PSM 哨兵序列重排 \
    #small[`<PRE>` 上文 `<SUF>` 下文 `<MID>`]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (13.2, 4.4), (17.8, 6.4), [
    双向感知自回归续写 \
    #small[生成中间段直至 `<EOT>`]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (0.0, 0.8), (5.2, 2.8), [
    客户端防抖与抢占 \
    #small[停顿触发，新键入即取消]
  ], stroke_c: c_gry, fill_c: bg_gry)

  card(draw, (6.1, 0.8), (11.9, 2.8), [
    增量前缀键值缓存 \
    #small[复用 3968 词元，预填充 3.5 ms]
  ], stroke_c: c_grn, fill_c: bg_grn)

  card(draw, (12.8, 0.8), (17.8, 2.8), [
    高接受率投机解码 \
    #small[单轮验 4 词元，总耗 86.5 ms]
  ], stroke_c: c_grn, fill_c: bg_grn)

  line((5.0, 5.4), (5.9, 5.4), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((12.3, 5.4), (13.2, 5.4), stroke: 1.0pt + c_blue, mark: arrow(c_blue))

  line((5.2, 1.8), (6.1, 1.8), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  line((11.9, 1.8), (12.8, 1.8), stroke: 1.0pt + c_grn, mark: arrow(c_grn))

  line((9.0, 4.4), (9.0, 2.8), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  content((10.9, 3.6), small(text(fill: c_blue)[推理层协同加速]))
  line((15.3, 2.8), (15.3, 4.4), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
})
