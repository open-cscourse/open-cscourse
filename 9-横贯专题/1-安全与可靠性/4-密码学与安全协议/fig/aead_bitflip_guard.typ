// 无认证流式加密按位翻转篡改对比 AEAD 先验签后解密防线
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.0), (17.6, 7.4), radius: 0.14, fill: slate_bg, stroke: 0.75pt + redc)
  content((8.8, 6.95), anchor: "center", text(fill: redc)[无完整性保护的流式加密按位翻转篡改])

  boxnode(draw, (0.4, 4.4), (5.5, 6.4),
    small[发送端流式异或\ $C = M xor "KS"(K, N)$],
    bg: white, c: slate)
  line((5.5, 5.4), (6.3, 5.4), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (6.3, 4.4), (11.3, 6.4),
    small(text(fill: redc)[主动对手盲改密文\ $C' = C xor Delta$]),
    bg: red_bg, c: redc)
  line((11.3, 5.4), (12.1, 5.4), stroke: 0.85pt + redc, mark: arrow(redc))

  boxnode(draw, (12.1, 4.4), (17.2, 6.4),
    small(text(fill: orange)[接收端静默解出伪造值\ $M' = M xor Delta$]),
    bg: orange_bg, c: orange)

  rect((0, 0.0), (17.6, 3.5), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((8.8, 3.05), anchor: "center", text(fill: green)[关联数据认证加密（AEAD）先验签后解密防线])

  boxnode(draw, (0.4, 0.4), (5.5, 2.5),
    small(text(fill: blue)[明文加密与包头绑定\ AAD, $N$, $C$ 共算 Tag]),
    bg: blue_bg, c: blue)
  line((5.5, 1.45), (6.3, 1.45), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (6.3, 0.4), (11.5, 2.5),
    small(text(fill: green)[解密前常数时间核验\ 比对 $"MAC"(K_m, "AAD" || N || C)$]),
    bg: green_bg, c: green)
  line((11.5, 1.45), (12.3, 1.45), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (12.3, 0.4), (17.2, 2.5),
    small(text(fill: green)[篡改任意比特即丢包\ 通过后还原明文 $M$]),
    bg: green_bg, c: green)
})
