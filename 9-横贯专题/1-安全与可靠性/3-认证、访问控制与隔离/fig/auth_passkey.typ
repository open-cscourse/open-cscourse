// 9.1.3 口令加盐内存困难哈希抗离线破解与 WebAuthn 域名绑定通行密钥抗钓鱼机理图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 13.96 cm，左栏 6.70 cm，间距 0.56 cm，右栏 6.70 cm

  // 左栏外框：口令存储与抗离线破解工程
  rect((0, 0.08), (6.70, 6.26), radius: 0.12, fill: accent.lighten(97%), stroke: 0.9pt + accent)
  content((3.35, 5.94), anchor: "center", text(fill: accent)[*口令存储演进与显存带宽屋顶线抗破解*])

  // 左上：脆弱无盐快速哈希
  rect((0.20, 3.50), (6.50, 5.56), radius: 0.10, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((3.35, 5.30), anchor: "center", small(text(fill: warn)[*脆弱方案（无盐单轮 SHA-256 快速哈希）*]))

  unit(draw, (0.36, 3.68), (3.24, 5.00),
    align(center)[#tiny[*预计算彩虹表通杀*\ 同口令生成相同摘要\ 一次查表击穿同口令户]],
    bg: white, c: warn, w: 0.75pt)

  unit(draw, (3.46, 3.68), (6.34, 5.00),
    align(center)[#tiny[*纯寄存器算力洪峰*\ 零片外显存带宽占用\ 单卡每秒试探 200 亿次]],
    bg: white, c: warn, w: 0.75pt)

  // 左下：加盐内存困难哈希 Argon2id
  rect((0.20, 0.28), (6.50, 3.26), radius: 0.10, fill: ok.lighten(95%), stroke: 0.85pt + ok)
  content((3.35, 3.00), anchor: "center", small(text(fill: ok)[*稳健方案（独立 128 位随机盐加 Argon2id）*]))

  unit(draw, (0.36, 1.74), (2.42, 2.72),
    align(center)[#tiny[*每户独立高熵盐*\ `Salt || 口令`\ 废除预计算表]],
    bg: white, c: ok)

  unit(draw, (2.76, 1.74), (6.34, 2.72),
    align(center)[#tiny[*64 MiB 动态工作内存*\ 4 轮读写耗 0.5 GiB 流量]],
    bg: ok.lighten(88%), c: ok)

  line((2.42, 2.23), (2.76, 2.23), stroke: 0.8pt + ok, mark: arrow(ok))

  unit(draw, (0.36, 0.44), (6.34, 1.48),
    align(center)[#tiny[*受限于 3200 GiB/s 显存带宽屋顶线（5.2.3）*\ 单卡吞吐压至 6400 次每秒，爆破减速 312.5 万倍]],
    bg: white, c: ok, w: 0.8pt)

  line((4.55, 1.74), (4.55, 1.48), stroke: 0.8pt + ok, mark: arrow(ok))

  // 右栏外框：WebAuthn / FIDO2 通行密钥抗钓鱼挑战响应
  rect((7.26, 0.08), (13.96, 6.26), radius: 0.12, fill: grey.lighten(35%), stroke: 0.9pt + ink)
  content((10.61, 5.94), anchor: "center", text(fill: ink)[*FIDO2 / WebAuthn 源域名绑定抗网络钓鱼*])

  // 硬件认证器与浏览器实测源域名
  unit(draw, (7.48, 4.38), (10.32, 5.56),
    align(center)[#small[*硬件安全密钥*]\ #tiny[私钥永不导出设备\ 按源域名派生密钥]],
    bg: ok.lighten(90%), c: ok)

  unit(draw, (10.82, 4.38), (13.74, 5.56),
    align(center)[#small[*浏览器可信内核*]\ #tiny[提取真实 TLS 域名\ 网页脚本无权伪造]],
    new: true)

  line((10.82, 4.97), (10.32, 4.97), stroke: 0.85pt + accent, mark: arrow(accent))

  // 合法路径
  unit(draw, (7.48, 2.52), (13.74, 3.86),
    align(center)[#small(text(fill: ok)[*直连真实站 `https://login.example.org`*])\
      #tiny[硬件对 `(login.example.org || 挑战 c)` 签名\ 真实服务端按自身源域名验签通过]],
    bg: ok.lighten(93%), c: ok, w: 0.85pt)

  line((8.90, 4.38), (8.90, 3.86), stroke: 0.85pt + ok, mark: arrow(ok))

  // 钓鱼中继阻断路径
  unit(draw, (7.48, 0.34), (13.74, 2.08),
    align(center)[#small(text(fill: warn)[*误入钓鱼站 `https://l0gin-phish.example.net`*])\
      #tiny[中继虽转发真实挑战 `c`，浏览器上报钓鱼源域名\
        签名绑定 `l0gin-phish.example.net` 错误域名\
        中继回真实站验签必然失败，根除实时钓鱼骗取]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)

  line((12.28, 4.38), (12.28, 4.10), (7.36, 4.10), (7.36, 1.21), (7.48, 1.21),
    stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
})
