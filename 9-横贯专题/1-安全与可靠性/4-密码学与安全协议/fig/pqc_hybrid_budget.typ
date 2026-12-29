// 量子算法不对称冲击与 X25519MLKEM768 经典加后量子混合密钥协商机理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.35), (17.6, 7.1), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  boxnode(draw, (0.4, 4.65), (8.5, 6.75),
    small(text(fill: green)[Grover 量子搜索仅具平方根加速\ AES-256 与 SHA-256 保持充裕安全裕度]),
    bg: green_bg, c: green)
  boxnode(draw, (9.1, 4.65), (17.2, 6.75),
    small(text(fill: redc)[Shor 量子算法多项式时间攻破数论难题\ RSA 与椭圆曲线 ECDHE / ECDSA 面临失效]),
    bg: red_bg, c: redc)

  rect((0, 0.0), (17.6, 3.95), radius: 0.14, fill: slate_bg, stroke: 0.75pt + blue)
  content((8.8, 3.52), anchor: "center", text(fill: blue)[X25519MLKEM768 混合密钥协商（单轮往返双向合计 2336 B）])

  boxnode(draw, (0.4, 1.85), (6.3, 3.05),
    small(text(fill: blue)[经典椭圆曲线 X25519 (64 B)]),
    bg: blue_bg, c: blue)
  boxnode(draw, (0.4, 0.35), (6.3, 1.55),
    small(text(fill: orange)[后量子模格 ML-KEM-768 (2272 B)]),
    bg: orange_bg, c: orange)

  line((6.3, 2.45), (7.2, 1.95), stroke: 0.85pt + blue, mark: arrow(blue))
  line((6.3, 0.95), (7.2, 1.45), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (7.2, 0.6), (11.7, 2.8),
    small(text(fill: blue)[拼接两路独立秘密\ 经 HKDF 统一派生\ $Z = Z_"ecc" || Z_"pq"$]),
    bg: blue_bg, c: blue)

  line((11.7, 1.7), (12.5, 1.7), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (12.5, 0.6), (17.2, 2.8),
    small(text(fill: green)[任一底座未被攻破\ 会话密钥即保密\ 阻断先收割后解密]),
    bg: green_bg, c: green)
})
