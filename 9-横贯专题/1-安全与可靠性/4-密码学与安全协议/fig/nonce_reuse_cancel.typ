// 同一密钥下重复使用随机数引发密钥流异或抵消与认证子密钥暴露
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 6.6), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)

  boxnode(draw, (0.4, 4.35), (6.1, 6.15),
    small(text(fill: orange)[报文一复用同一对 $(K, N)$\ $C_1 = M_1 xor "KS"(K, N)$]),
    bg: orange_bg, c: orange)

  boxnode(draw, (0.4, 1.95), (6.1, 3.75),
    small(text(fill: orange)[报文二复用同一对 $(K, N)$\ $C_2 = M_2 xor "KS"(K, N)$]),
    bg: orange_bg, c: orange)

  line((6.1, 5.25), (7.1, 4.4), stroke: 0.85pt + redc, mark: arrow(redc))
  line((6.1, 2.85), (7.1, 3.7), stroke: 0.85pt + redc, mark: arrow(redc))

  boxnode(draw, (7.1, 2.85), (11.9, 5.25),
    small(text(fill: redc)[截获密文按位异或\ 相同密钥流相消\ $C_1 xor C_2 = M_1 xor M_2$]),
    bg: red_bg, c: redc)

  line((11.9, 4.05), (12.7, 4.05), stroke: 0.85pt + redc, mark: arrow(redc))

  boxnode(draw, (12.7, 2.85), (17.2, 5.25),
    small(text(fill: redc)[已知协议头 $M_1$\ 直接剥离机密 $M_2$\ 机密性彻底瓦解]),
    bg: white, c: redc)

  boxnode(draw, (0.4, 0.35), (17.2, 1.5),
    small(text(fill: redc)[AES-GCM 复用随机数还会暴露有限域认证子密钥 $H$，使对手得以伪造任意认证标签]),
    bg: red_bg, c: redc)
})
