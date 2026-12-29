#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  content((8.3, 5.15), small[隐式神经辐射场沿每条视线密集调用多层感知机])
  card(draw, (0.0, 3.2), (3.7, 4.75), [像素视线采样\ #small[每条光线逾百点]], sc: grey-s, fc: grey-f)
  card(draw, (4.3, 3.2), (8.2, 4.75), [逐点查询 MLP\ #small[百万次稠密求值]], sc: orange-s, fc: orange-f)
  card(draw, (8.8, 3.2), (12.4, 4.75), [光线体积积分\ #small[含大量空白点]], sc: grey-s, fc: grey-f)
  card(draw, (13.0, 3.2), (16.6, 4.75), [低于 1 帧每秒\ #small[受限于网络耗时]], sc: orange-s, fc: orange-f)

  line((3.7, 3.98), (4.3, 3.98), stroke: 0.85pt + orange-s, mark: arrow(orange-s))
  line((8.2, 3.98), (8.8, 3.98), stroke: 0.85pt + grey-s, mark: arrow(grey-s))
  line((12.4, 3.98), (13.0, 3.98), stroke: 0.85pt + orange-s, mark: arrow(orange-s))

  content((8.3, 2.35), small[显式三维高斯泼溅经屏幕图块排序光栅化免除网络求值])
  card(draw, (0.0, 0.4), (3.7, 1.95), [三维高斯椭球\ #small[空气区零存储]], sc: blue-s, fc: blue-f)
  card(draw, (4.3, 0.4), (8.2, 1.95), [$16 times 16$ 屏幕图块\ #small[片上深度排序]], sc: blue-s, fc: blue-f)
  card(draw, (8.8, 0.4), (12.4, 1.95), [图块透明度混合\ #small[遮挡早停截断]], sc: green-s, fc: green-f)
  card(draw, (13.0, 0.4), (16.6, 1.95), [超 100 帧每秒\ #small[实时高清渲染]], sc: green-s, fc: green-f)

  line((3.7, 1.18), (4.3, 1.18), stroke: 0.85pt + blue-s, mark: arrow(blue-s))
  line((8.2, 1.18), (8.8, 1.18), stroke: 0.85pt + green-s, mark: arrow(green-s))
  line((12.4, 1.18), (13.0, 1.18), stroke: 0.85pt + green-s, mark: arrow(green-s))
})
