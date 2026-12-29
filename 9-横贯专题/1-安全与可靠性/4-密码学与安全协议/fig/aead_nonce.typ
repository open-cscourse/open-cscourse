// 9.1.4 四大原语职责边界与 AEAD 抗位翻转篡改及 Nonce 复用泄密机理
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.90
  let cw = 3.25
  let cg = 0.30

  content((W / 2, 7.88), anchor: "center",
    small(text(fill: ink)[*四大密码学原语的严格职责边界（各司其职，严禁混用）*]))

  let cards = (
    (0 * (cw + cg), accent, [*认证加密 AEAD*],
      [通信双方共享对称密钥 \ 兼顾密文机密与完整性 \ 认证未加密包头 AAD \ 代表算法为 AES-GCM]),
    (1 * (cw + cg), ink, [*密码学哈希函数*],
      [无密钥提取定长摘要 \ 具单向与抗碰撞属性 \ 碰撞界 $2^(n\/2)$ 次求值 \ 单独用不防主动篡改]),
    (2 * (cw + cg), ok, [*公钥协商与封装*],
      [跨公网建立共享秘密 \ 依托数论或格困难问题 \ 仅协商短对称会话密钥 \ 不直接加密大块数据]),
    (3 * (cw + cg), gold, [*数字签名算法*],
      [私钥签名且公钥验签 \ 保证来源认证与完整 \ 签名不含消息新鲜性 \ 须配序号防旧包重放]),
  )

  for (x, col, title, desc) in cards {
    unit(draw, (x, 5.36), (x + cw, 7.56),
      align(center)[#small(text(fill: col)[#title]) \ #tiny(desc)],
      bg: col.lighten(94%), c: col, w: 0.8pt)
  }

  // 左下框 无认证流式加密位翻转 vs AEAD 先验签后解密
  let lw = 6.75
  rect((0, 0.08), (lw, 5.06), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink)
  content((lw / 2, 4.76), anchor: "center",
    small(text(fill: ink)[*无认证流加密位翻转与 AEAD 防护对比*]))

  unit(draw, (0.22, 2.62), (lw - 0.22, 4.46),
    align(center)[#small(text(fill: warn)[*单纯 CTR 流加密（无完整性保护）*])\
      #tiny[加密算式为 $C = M xor "KS"(K, N)$\
        攻击者按位翻转密文得 $C' = C xor Delta$\
        解密得 $M' = M xor Delta$，静默篡改金额]],
    bg: warn.lighten(93%), c: warn, w: 0.8pt)

  unit(draw, (0.22, 0.28), (lw - 0.22, 2.40),
    align(center)[#small(text(fill: ok)[*AEAD 关联数据认证加密（先验签后解密）*])\
      #tiny[包头 $"AAD"$、$N$ 与密文 $C$ 共算认证标签\
        $"Tag" = "MAC"(K_m, "AAD" || N || C)$\
        篡改包头或密文任意 1 比特即验签拒收]],
    bg: ok.lighten(93%), c: ok, w: 0.8pt)

  // 右下框 Nonce 复用灾难
  let rx = 7.15
  rect((rx, 0.08), (W, 5.06), radius: 0.12, fill: warn.lighten(95%), stroke: 0.85pt + warn)
  content((rx + lw / 2, 4.76), anchor: "center",
    small(text(fill: warn)[*同一密钥 $K$ 下重复使用 $N$ 的灾难*]))

  unit(draw, (rx + 0.24, 3.54), (rx + 3.22, 4.44),
    align(center)[#tiny[报文一复用 $(K, N)$\ $C_1 = M_1 xor "KS"(K, N)$]],
    bg: white, c: warn, w: 0.75pt)
  unit(draw, (rx + 3.53, 3.54), (W - 0.24, 4.44),
    align(center)[#tiny[报文二复用 $(K, N)$\ $C_2 = M_2 xor "KS"(K, N)$]],
    bg: white, c: warn, w: 0.75pt)

  line((rx + 1.73, 3.54), (rx + lw / 2 - 0.35, 3.04), stroke: 0.8pt + warn, mark: arrow(warn))
  line((rx + 5.02, 3.54), (rx + lw / 2 + 0.35, 3.04), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (rx + 0.24, 1.88), (W - 0.24, 3.02),
    align(center)[#small(text(fill: warn)[*密文异或使伪随机密钥流彻底抵消*])\
      #tiny[$C_1 xor C_2 = M_1 xor M_2$]],
    bg: warn.lighten(88%), c: warn, w: 0.85pt)

  unit(draw, (rx + 0.24, 0.28), (W - 0.24, 1.70),
    align(center)[#tiny[已知固定协议头 $M_1$ 即可直接解出机密 $M_2$\
      在 AES-GCM 中更可联立方程解出认证子密钥\
      使攻击者得以凭空伪造任意合法认证密文]],
    bg: white, c: warn, w: 0.75pt)
})
