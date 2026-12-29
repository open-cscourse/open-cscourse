#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 2.1), (3.9, 3.95), [三维因果 VAE\ #small[$4 times 8 times 8$ 时空压缩\ 潜词元降 256 倍]], sc: blue-s, fc: blue-f)
  card(draw, (4.4, 2.1), (8.3, 3.95), [时空稀疏注意力\ #small[时空分解或滑窗块\ 跳过远距近零块]], sc: blue-s, fc: blue-f)
  card(draw, (8.8, 2.1), (12.7, 3.95), [调制漂移特征缓存\ #small[平缓步跳过深层层\ 复用历史残差特征]], sc: green-s, fc: green-f)
  card(draw, (13.2, 2.1), (17.1, 3.95), [因果分块流式解码\ #small[块间量化键值缓存\ 亚秒级首帧输出]], sc: orange-s, fc: orange-f)

  line((3.9, 3.02), (4.4, 3.02), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  line((8.3, 3.02), (8.8, 3.02), stroke: 0.85pt + green-s, mark: arrow(green-s))
  line((12.7, 3.02), (13.2, 3.02), stroke: 0.85pt + orange-s, mark: arrow(orange-s))

  card(draw, (7.9, 0.25), (13.6, 1.35), [#small[累积漂移超阈值时重算刷新缓存]], sc: grey-s, fc: grey-f)
  line((10.75, 2.1), (10.75, 1.35), stroke: 0.8pt + grey-s, mark: arrow(grey-s))
})
