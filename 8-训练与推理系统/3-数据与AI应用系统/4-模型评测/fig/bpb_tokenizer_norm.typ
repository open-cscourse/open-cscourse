// 跨分词器困惑度失配与每字节比特数归一化
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  content((8.7, 5.55), title-txt(blue-s)[恒定原始字节分母消除异构词表压缩率假象])

  rbox(draw, (0.0, 1.5), (3.8, 4.3), [保留测试语料\ 400,000 B\ (UTF-8 编码)], fill: gray-f, stroke-col: gray-s)

  // 上支路：32k 词表模型 A
  rbox(draw, (4.6, 3.2), (8.9, 5.0), [32k 词表模型 A\ 125,000 词元\ (3.20 B / 词元)], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (9.6, 3.2), (13.2, 5.0), [PPL = 6.69\ 表面读数更低], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (13.9, 3.2), (17.5, 5.0), [BPB = 0.8566\ 真实似然偏低], fill: gray-f, stroke-col: gray-s)

  // 下支路：128k 词表模型 B
  rbox(draw, (4.6, 0.8), (8.9, 2.6), [128k 词表模型 B\ 100,000 词元\ (4.00 B / 词元)], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (9.6, 0.8), (13.2, 2.6), [PPL = 8.58\ 大词表惩罚假象], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (13.9, 0.8), (17.5, 2.6), [BPB = 0.7754\ 真实压缩更优], fill: green-f, stroke-col: green-s)

  line((3.8, 3.5), (4.6, 4.1), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  line((3.8, 2.3), (4.6, 1.7), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  line((8.9, 4.1), (9.6, 4.1), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  line((13.2, 4.1), (13.9, 4.1), stroke: 0.9pt + gray-s, mark: arr(gray-s))
  line((8.9, 1.7), (9.6, 1.7), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  line((13.2, 1.7), (13.9, 1.7), stroke: 0.9pt + green-s, mark: arr(green-s))
})
