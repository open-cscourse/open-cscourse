// 无认证纯迪菲-赫尔曼密钥交换遭主动中间人双向替换劫持机理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 6.7), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)

  boxnode(draw, (0.4, 1.75), (5.0, 6.25),
    small(text(fill: blue)[客户端\ 私密指数 $a$\ 发出 $g^a mod p$\ 算出左段密钥\ $K_1 = g^(a m_2) mod p$]),
    bg: blue_bg, c: blue)

  boxnode(draw, (6.3, 1.75), (11.3, 6.25),
    small(text(fill: redc)[主动中间人对手\ 拦截两端公开模幂\ 自选指数 $m_1$ 与 $m_2$\ 同时握有 $K_1$ 与 $K_2$\ 解密篡改后重封装]),
    bg: red_bg, c: redc)

  boxnode(draw, (12.6, 1.75), (17.2, 6.25),
    small(text(fill: green)[真实服务端\ 私密指数 $b$\ 发出 $g^b mod p$\ 算出右段密钥\ $K_2 = g^(b m_1) mod p$]),
    bg: green_bg, c: green)

  line((5.0, 4.9), (6.3, 4.9), stroke: 0.85pt + blue, mark: arrow(blue))
  content((5.65, 5.32), anchor: "center", tiny(text(fill: blue)[$g^a$]))
  line((6.3, 3.2), (5.0, 3.2), stroke: 0.85pt + redc, mark: arrow(redc))
  content((5.65, 3.62), anchor: "center", tiny(text(fill: redc)[$g^(m_2)$]))

  line((11.3, 4.9), (12.6, 4.9), stroke: 0.85pt + redc, mark: arrow(redc))
  content((11.95, 5.32), anchor: "center", tiny(text(fill: redc)[$g^(m_1)$]))
  line((12.6, 3.2), (11.3, 3.2), stroke: 0.85pt + green, mark: arrow(green))
  content((11.95, 3.62), anchor: "center", tiny(text(fill: green)[$g^b$]))

  boxnode(draw, (0.4, 0.3), (17.2, 1.45),
    small(text(fill: orange)[公开模幂不含主体身份标识，通信两端误以为端到端保密而全程对中间人透明]),
    bg: orange_bg, c: orange)
})
