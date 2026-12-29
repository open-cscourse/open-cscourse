// X.509 三级证书签名信任链与证书透明度（CT）公开默克尔树审计闭环
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 3.85), (17.6, 7.0), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 6.55), anchor: "center", [X.509 三级数字证书签名信任链])

  boxnode(draw, (0.4, 4.2), (5.4, 6.1),
    small(text(fill: blue)[离线根 CA 信任锚\ 预置本地根证书库]),
    bg: blue_bg, c: blue)
  line((5.4, 5.15), (6.3, 5.15), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (6.3, 4.2), (11.3, 6.1),
    small(text(fill: blue)[在线中间 CA 证书\ 承接自动域名核验]),
    bg: blue_bg, c: blue)
  line((11.3, 5.15), (12.2, 5.15), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (12.2, 4.2), (17.2, 6.1),
    small(text(fill: green)[网站短期叶证书\ 绑定域名与公钥]),
    bg: green_bg, c: green)

  line((8.8, 3.85), (8.8, 3.3), stroke: 0.85pt + orange, mark: arrow(orange))

  rect((0, 0.0), (17.6, 3.3), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((8.8, 2.88), anchor: "center", text(fill: green)[证书透明度（CT）公开默克尔树只追加审计闭环])

  boxnode(draw, (0.4, 0.4), (5.4, 2.45),
    small(text(fill: orange)[公开只追加 CT 日志\ 追加证书签发 SCT]),
    bg: orange_bg, c: orange)
  line((5.4, 1.42), (6.3, 1.42), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (6.3, 0.4), (11.3, 2.45),
    small(text(fill: green)[浏览器强制准入核验\ 无多源 SCT 即拒收]),
    bg: green_bg, c: green)
  line((11.3, 1.42), (12.2, 1.42), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (12.2, 0.4), (17.2, 2.45),
    small(text(fill: blue)[域名方持续扫描日志\ 秒级捕获冒签证书]),
    bg: blue_bg, c: blue)
})
