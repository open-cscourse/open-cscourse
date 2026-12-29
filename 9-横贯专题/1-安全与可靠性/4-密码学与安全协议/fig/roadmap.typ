// 9.1.4 密码学与安全协议开篇逻辑结构导图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.20
  let gap = 0.40
  let W = 4 * bw + 3 * gap  // 14.00 cm

  unit(draw, (0, 5.72), (W, 6.74),
    align(center)[*信任收缩视角（从 9.1.2 至 9.1.3 本机隔离转向完全不可信的公共网络与远端介质）*\
      #small[操作系统权限检查无法跨越公网路由，须借计算困难性将对整条物理信道的信任收缩为对极短密钥的信任]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  let g1w = 2 * bw + gap
  let g2x = 2 * (bw + gap)
  unit(draw, (0, 4.70), (g1w, 5.30),
    align(center)[#small(text(fill: accent)[*第一部分 密码学原语与严明职责边界*])],
    bg: accent.lighten(93%), c: accent, w: 0.8pt)
  unit(draw, (g2x, 4.70), (W, 5.30),
    align(center)[#small(text(fill: gold)[*第二部分 密钥分发与安全传输协议*])],
    bg: gold.lighten(92%), c: gold, w: 0.8pt)

  line((g1w / 2, 5.72), (g1w / 2, 5.30), stroke: 0.8pt + ink, mark: arrow(ink))
  line((g2x + g1w / 2, 5.72), (g2x + g1w / 2, 5.30), stroke: 0.8pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), accent, [*对称密码与认证加密*],
      [柯克霍夫原则与伪随机性 \ ECB 统计泄露与位翻转篡改 \ MAC 与 AEAD 认证加密 \ Nonce 禁止复用铁律]),
    (1 * (bw + gap), accent, [*哈希碰撞与公钥演进*],
      [单向抗原像与抗碰撞属性 \ 生日悖论 $2^(n\/2)$ 碰撞界 \ ECDHE 协商与混合加密 \ 数字签名与后量子格密码]),
    (2 * (bw + gap), gold, [*PKI 信任链与透明度*],
      [纯 DH 主动中间人劫持 \ X.509 证书与 CA 信任链 \ 根 CA 木桶效应与吊销两难 \ 证书透明度 CT 公开审计]),
    (3 * (bw + gap), gold, [*TLS 1.3 与抗重放*],
      [`1-RTT` 握手与转录哈希 \ HKDF 密钥派生状态树 \ 临时私钥即焚与前向保密 \ `0-RTT` 重放风险与新鲜性]),
  )

  for (x, col, title, detail) in cols {
    line((x + bw / 2, 4.70), (x + bw / 2, 4.30), stroke: 0.75pt + col, mark: arrow(col))
    unit(draw, (x, 1.80), (x + bw, 4.28),
      align(center)[#text(fill: col)[#title] \ #v(3pt) #tiny(detail)],
      bg: col.lighten(94%), c: col, w: 0.85pt)
  }

  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    let c_arr = if i == 1 { gold } else if i == 0 { accent } else { gold }
    line((x_from + 0.03, 3.04), (x_to - 0.03, 3.04), stroke: 0.8pt + c_arr, mark: arrow(c_arr))
  }

  line((W / 2, 1.80), (W / 2, 1.30), stroke: 0.85pt + ink, mark: arrow(ink))
  content((W / 2 + 0.16, 1.55), anchor: "west", tiny[为后续存储、硬件与验证提供密码基石])

  unit(draw, (0, 0.08), (W, 1.26),
    align(center)[*支撑后续全栈安全与交叉专题*\
      #tiny[默克尔树可验证存储与洋葱路由(9.1.5)、常数时间抗侧信道与远程证明(9.1.6)\ 加密协议形式化验证(9.1.9)以及抗 Shor 量子攻击的后量子密码迁移(9.2.2)]],
    new: false, w: 0.85pt)
})
