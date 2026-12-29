// 9.1.3 FIDO2 与 WebAuthn 源域名绑定通行密钥抗网络钓鱼协议。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧客户端可信基座
  rect((0.0, 0.4), (5.8, 6.8), radius: 0.16, fill: grey_f, stroke: 0.85pt + grey_s)
  content((2.9, 6.3), anchor: "center", text(fill: grey_s)[本地终端受保护侧])

  boxnode(draw, (0.4, 3.8), (5.4, 5.7),
    [浏览器可信内核 \ #small[提取底层 TLS 源域名 \ 脚本无权伪造参数]],
    bg: blue_f, c: blue_s)

  boxnode(draw, (0.4, 0.9), (5.4, 2.8),
    [硬件安全密钥芯片 \ #small[私钥永不离开硬件 \ 签名绑定源域名与挑战]],
    bg: green_f, c: green_s)

  line((2.9, 3.8), (2.9, 2.8), stroke: 0.9pt + blue_s, mark: arrow(blue_s))

  // 右上：合法登录直连路径
  boxnode(draw, (6.8, 3.9), (11.6, 6.4),
    [直连真实登录站点 \ #small[`login.example.org` \ 签入真实域名与挑战]],
    bg: white, c: green_s)

  boxnode(draw, (12.4, 3.9), (17.2, 6.4),
    [真实服务端验签 \ #small[核对自身源域名一致 \ 认证安全放行]],
    bg: green_f, c: green_s)

  line((5.4, 4.9), (6.8, 4.9), stroke: 0.9pt + green_s, mark: arrow(green_s))
  line((11.6, 5.15), (12.4, 5.15), stroke: 0.9pt + green_s, mark: arrow(green_s))

  // 右下：钓鱼中继阻断路径
  boxnode(draw, (6.8, 0.6), (11.6, 3.1),
    [误入高仿钓鱼中继站 \ #small[`l0gin-phish.net` \ 内核诚实上报钓鱼域名]],
    bg: orange_f, c: orange_s)

  boxnode(draw, (12.4, 0.6), (17.2, 3.1),
    [中继转发回真实站 \ #small[源域名与预期不匹配 \ 验签确定性失败]],
    bg: white, c: orange_s)

  line((5.4, 1.85), (6.8, 1.85), stroke: (paint: orange_s, thickness: 0.9pt, dash: "dashed"), mark: arrow(orange_s))
  line((11.6, 1.85), (12.4, 1.85), stroke: (paint: orange_s, thickness: 0.9pt, dash: "dashed"), mark: arrow(orange_s))
})
