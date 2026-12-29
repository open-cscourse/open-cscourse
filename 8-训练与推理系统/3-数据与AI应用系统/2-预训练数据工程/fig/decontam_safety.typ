// 8.3.2 基准评测双层去污染与个人身份信息原地占位脱敏
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 上半区
  rect((0.0, 4.15), (17.4, 8.15), radius: 0.18, fill: gray-f, stroke: 0.8pt + blue-s)
  content((8.7, 7.68), title-txt(blue-s)[基准评测集双层去污染防线])

  rbox(draw, (0.4, 5.75), (4.2, 7.05), [待检训练语料], fill: white, stroke-col: gray-s)
  line((4.2, 6.4), (4.85, 6.4), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  rbox(draw, (4.85, 5.75), (10.75, 7.05), [归一化 13-gram 哈希表\ 精确拦截原题字面转载], fill: blue-f, stroke-col: blue-s)
  line((10.75, 6.4), (11.4, 6.4), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  rbox(draw, (11.4, 5.75), (17.0, 7.05), [多语言双编码器加 ANN\ 检出跨语种翻译与改写], fill: blue-f, stroke-col: blue-s)

  rbox(draw, (4.85, 4.45), (17.0, 5.4), [剔除命中污染样本或挖除上下文窗口，放行干净文档], fill: orange-f, stroke-col: orange-s)

  line((8.7, 4.15), (8.7, 3.65), stroke: 0.9pt + green-s, mark: arr(green-s))

  // 下半区
  rect((0.0, 0.0), (17.4, 3.65), radius: 0.18, fill: gray-f, stroke: 0.8pt + green-s)
  content((8.7, 3.18), title-txt(green-s)[PII 原地占位脱敏与有害内容分级过滤])

  rbox(draw, (0.4, 1.35), (8.5, 2.7), [DFA 正则加信息熵与 NER\ 替换为 `<EMAIL>` 与 `<SECRET_KEY>`], fill: green-f, stroke-col: green-s)
  rbox(draw, (8.9, 1.35), (17.0, 2.7), [安全分级分类器\ 清零攻击载荷，保留防御文献], fill: red-f, stroke-col: red-s)
  rbox(draw, (0.4, 0.25), (17.0, 1.1), [抹除明文隐私凭证并保留周边开源代码语法结构], fill: white, stroke-col: green-s)
})
