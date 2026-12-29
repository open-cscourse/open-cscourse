// 9.1.4 无认证密钥交换主动中间人劫持与 PKI 信任链及证书透明度审计架构
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.90
  let lw = 6.55
  let rx = 6.95
  let rw = W - rx

  // 左半面板 纯 DH 主动中间人攻击
  rect((0, 0.08), (lw, 7.26), radius: 0.12, fill: warn.lighten(96%), stroke: 0.85pt + warn)
  content((lw / 2, 6.94), anchor: "center",
    small(text(fill: warn)[*纯 Diffie-Hellman 无认证中间人劫持*]))

  unit(draw, (0.22, 5.56), (1.98, 6.52),
    align(center)[#small[*客户端*]\ #tiny[私密指数 $a$]], bg: white, c: accent, w: 0.8pt)
  unit(draw, (2.38, 5.56), (4.16, 6.52),
    align(center)[#small(text(fill: warn)[*中间人*])\ #tiny[私密 $m_1, m_2$]], bg: warn.lighten(89%), c: warn, w: 0.85pt)
  unit(draw, (4.56, 5.56), (6.33, 6.52),
    align(center)[#small[*服务端*]\ #tiny[私密指数 $b$]], bg: white, c: accent, w: 0.8pt)

  line((1.10, 5.56), (1.10, 1.96), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))
  line((3.27, 5.56), (3.27, 1.96), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"))
  line((5.44, 5.56), (5.44, 1.96), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))

  line((1.14, 4.94), (3.21, 4.94), stroke: 0.8pt + accent, mark: arrow(accent))
  content((2.18, 5.16), anchor: "center", tiny[发 $g^a mod p$])

  line((3.33, 4.72), (5.38, 4.72), stroke: 0.8pt + warn, mark: arrow(warn))
  content((4.36, 4.94), anchor: "center", tiny(text(fill: warn)[换为 $g^(m_1)$]))

  line((5.38, 3.84), (3.33, 3.84), stroke: 0.8pt + accent, mark: arrow(accent))
  content((4.36, 4.06), anchor: "center", tiny[发 $g^b mod p$])

  line((3.21, 3.62), (1.14, 3.62), stroke: 0.8pt + warn, mark: arrow(warn))
  content((2.18, 3.84), anchor: "center", tiny(text(fill: warn)[换为 $g^(m_2)$]))

  unit(draw, (0.22, 2.28), (3.12, 3.12),
    align(center)[#tiny[左段协商密钥\ $K_1 = g^(a m_2) mod p$]], bg: white, c: warn, w: 0.75pt)
  unit(draw, (3.42, 2.28), (6.33, 3.12),
    align(center)[#tiny[右段协商密钥\ $K_2 = g^(b m_1) mod p$]], bg: white, c: warn, w: 0.75pt)

  unit(draw, (0.22, 0.28), (6.33, 1.80),
    align(center)[#tiny[中间人同时握有 $K_1$ 与 $K_2$，用 $K_1$ 解密客户端\
      报文窃听篡改后再用 $K_2$ 重加密发往服务端\
      因缺乏公钥身份认证，通信两端毫无察觉]],
    bg: white, c: warn, w: 0.75pt)

  // 右半面板 PKI 信任链与 CT 证书透明度
  rect((rx, 0.08), (W, 7.26), radius: 0.12, fill: grey.lighten(55%), stroke: 0.85pt + accent)
  content((rx + rw / 2, 6.94), anchor: "center",
    small(text(fill: accent)[*PKI 证书信任链与证书透明度公开审计*]))

  unit(draw, (rx + 0.20, 5.56), (rx + 2.16, 6.52),
    align(center)[#small(text(fill: accent)[*离线根 CA*])\ #tiny[预置信任锚]],
    bg: accent.lighten(92%), c: accent, w: 0.8pt)
  unit(draw, (rx + 2.48, 5.56), (rx + 4.46, 6.52),
    align(center)[#small(text(fill: accent)[*中间 CA*])\ #tiny[在线签发者]],
    bg: accent.lighten(92%), c: accent, w: 0.8pt)
  unit(draw, (rx + 4.78, 5.56), (W - 0.20, 6.52),
    align(center)[#small(text(fill: ok)[*叶证书*])\ #tiny[域名绑公钥]],
    bg: ok.lighten(92%), c: ok, w: 0.8pt)

  line((rx + 2.18, 6.04), (rx + 2.46, 6.04), stroke: 0.8pt + accent, mark: arrow(accent))
  line((rx + 4.48, 6.04), (rx + 4.76, 6.04), stroke: 0.8pt + ok, mark: arrow(ok))

  unit(draw, (rx + 0.20, 4.00), (W - 0.20, 5.32),
    align(center)[#tiny(text(fill: warn)[*传统 PKI 的两大结构短板*])\
      #tiny[木桶效应使任一受信任 CA 沦陷即可伪造站点\
        在线吊销查询难以兼顾浏览隐私与高可用性]],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  unit(draw, (rx + 0.20, 1.98), (rx + 3.34, 3.80),
    align(center)[#small(text(fill: ok)[*CT 默克尔树日志*])\
      #tiny[只追加公开审计账本\ 新签证书须登记入树\ 返回签名时间戳 SCT]],
    bg: ok.lighten(93%), c: ok, w: 0.8pt)

  unit(draw, (rx + 3.62, 1.98), (W - 0.20, 3.80),
    align(center)[#small(text(fill: accent)[*客户端与域名监控*])\
      #tiny[浏览器强制核验 SCT\ 域名方持续扫描日志\ 秒级捕获冒名签发]],
    bg: accent.lighten(93%), c: accent, w: 0.8pt)

  line((rx + 3.36, 2.89), (rx + 3.60, 2.89), stroke: 0.8pt + ok, mark: arrow(ok))

  unit(draw, (rx + 0.20, 0.28), (W - 0.20, 1.80),
    align(center)[#tiny[*现代工程组合解法*\
      以自动化短期证书收缩吊销时间窗口，配合\
      证书透明度（CT）公开默克尔树审计（9.1.5）\
      把对 CA 的盲目信任转化为全网可验证监督]],
    bg: white, c: ok, w: 0.8pt)
})
