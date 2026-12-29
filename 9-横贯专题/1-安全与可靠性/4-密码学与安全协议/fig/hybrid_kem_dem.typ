// 公钥密钥封装（KEM）与高速对称认证加密（DEM）协同的混合加密架构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 6.9), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 6.45), anchor: "center", [公钥密钥封装与高速对称认证加密协同的混合加密架构])

  boxnode(draw, (0.4, 3.7), (5.6, 5.8),
    small(text(fill: blue)[公钥密钥封装 KEM\ 用接收方公钥 $p k$\ 封装 32 B 会话密钥 $K$]),
    bg: blue_bg, c: blue)

  line((5.6, 4.75), (12.0, 4.75), stroke: 0.85pt + blue, mark: arrow(blue))
  content((8.8, 5.18), anchor: "center", tiny(text(fill: blue)[公网传输短封装密文]))

  boxnode(draw, (12.0, 3.7), (17.2, 5.8),
    small(text(fill: blue)[私钥解封装还原\ 用接收方私钥 $s k$\ 解出相同会话密钥 $K$]),
    bg: blue_bg, c: blue)

  line((3.0, 3.7), (3.0, 2.7), stroke: 0.85pt + slate, mark: arrow(slate))
  line((14.6, 3.7), (14.6, 2.7), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (0.4, 0.5), (5.6, 2.7),
    small(text(fill: green)[对称认证加密 DEM\ 以 $K$ 高速封装业务流\ 输出密文 $C$ 与 Tag]),
    bg: green_bg, c: green)

  line((5.6, 1.6), (12.0, 1.6), stroke: 0.85pt + green, mark: arrow(green))
  content((8.8, 2.02), anchor: "center", tiny(text(fill: green)[高速传输大体积认证密文流]))

  boxnode(draw, (12.0, 0.5), (17.2, 2.7),
    small(text(fill: green)[对称验签与高速解密\ 常数时间核验 Tag\ 还原完整业务明文]),
    bg: green_bg, c: green)
})
