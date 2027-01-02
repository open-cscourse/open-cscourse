// 芯片硬件信任根、度量启动链与防重放远程证明协议
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.35), (17.8, 7.95), radius: 0.14, fill: slate_bg, stroke: 0.75pt + blue)
  content((8.9, 7.5), anchor: "center", text(fill: blue)[硬件信任根：安全启动（事前阻断）与度量启动（不可逆取证）])

  boxnode(draw, (0.4, 4.75), (4.4, 6.95),
    small(text(fill: blue)[掩膜 Boot ROM\ + eFuse 根钥\ 出厂固化]),
    bg: blue_bg, c: blue)
  line((4.4, 5.85), (5.1, 5.85), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (5.1, 4.75), (9.3, 6.95),
    small(text(fill: green)[安全启动验签\ UEFI -> 引导 -> 内核\ 签名非法拒启]),
    bg: green_bg, c: green)
  line((9.3, 5.85), (10.0, 5.85), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (10.0, 4.75), (17.4, 6.95),
    small(text(fill: orange)[TPM 2.0 PCR 单向扩展\ $"PCR"_k = H("PCR"_(k-1) || H("code"_k))$\ 禁覆写，顺序与内容敏感]),
    bg: orange_bg, c: orange)

  rect((0, 0.0), (17.8, 3.85), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((8.9, 3.4), anchor: "center", text(fill: green)[带新鲜挑战数 Nonce 的硬件远程证明闭环])

  boxnode(draw, (0.4, 0.45), (5.2, 2.85),
    small(text(fill: blue)[远端验证者\ 1. 发随机数 Nonce\ 4. 验链、Nonce 与哈希]),
    bg: blue_bg, c: blue)

  line((5.2, 2.15), (12.6, 2.15), stroke: 0.85pt + blue, mark: arrow(blue))
  content((8.9, 2.5), anchor: "center", tiny(text(fill: blue)[挑战数 Nonce（防重放）]))

  line((12.6, 1.15), (5.2, 1.15), stroke: 0.85pt + green, mark: arrow(green))
  content((8.9, 0.78), anchor: "center", tiny(text(fill: green)[硬件签名(PCR / MRENCLAVE || Nonce) + 证书链]))

  boxnode(draw, (12.6, 0.45), (17.4, 2.85),
    small(text(fill: green)[远端芯片引擎\ 2. 读 PCR / 飞地摘要\ 3. 硬件私钥签名]),
    bg: green_bg, c: green)
})
