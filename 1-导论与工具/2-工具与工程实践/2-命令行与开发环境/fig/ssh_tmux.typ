// 1.2.2 SSH 密钥认证、端口转发隧道与 tmux 会话断线驻留架构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.2), (5.1, 6.0), radius: 0.14, fill: grey, stroke: 0.8pt + ink)
  content((2.55, 5.58), anchor: "center", small[*本地客户端主机*])

  unit(draw, (0.3, 3.2), (4.8, 5.0),
    align(center)[*SSH 客户端与私钥*\
      #tiny[`id_ed25519` 私钥签名认证] \
      #tiny[`ProxyJump` 穿透跳板节点]],
    new: false)

  unit(draw, (0.3, 0.6), (4.8, 2.4),
    align(center)[*本地浏览器视图*\
      #tiny[访问本机 `127.0.0.1:8888`] \
      #tiny[安全查看远端监控面板]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (5.9, 1.2), (10.6, 4.9),
    align(center)[*SSH 加密传输隧道*\
      #v(3pt)
      #tiny[非对称密钥挑战应答] \
      #tiny[`-L` 本地回环端口转发] \
      #tiny[闪断仅解绑外层连接]],
    bg: accent.lighten(91%), c: accent, w: 0.9pt)

  rect((11.4, 0.2), (17.6, 6.0), radius: 0.14, fill: white, stroke: 0.85pt + accent)
  content((14.5, 5.58), anchor: "center", small(text(fill: accent)[*远端无头计算服务器*]))

  unit(draw, (11.7, 3.2), (17.3, 5.0),
    align(center)[*常驻 `tmux server` 守护进程*\
      #tiny[独立托管伪终端与分屏面板] \
      #tiny[隔离 `SIGHUP` 保障长任务续跑]],
    new: true, w: 0.9pt)

  unit(draw, (11.7, 0.6), (17.3, 2.4),
    align(center)[*远端内网剖析仪表盘*\
      #tiny[仅监听回环 `127.0.0.1:6006`] \
      #tiny[零公网端口暴露风险]],
    bg: okc.lighten(90%), c: okc)

  line((4.8, 4.1), (5.9, 3.7), stroke: 0.85pt + accent, mark: arrow(accent))
  line((10.6, 3.7), (11.7, 4.1), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.7, 1.5), (10.6, 2.3), stroke: 0.85pt + okc, mark: arrow(okc))
  line((5.9, 2.3), (4.8, 1.5), stroke: 0.85pt + okc, mark: arrow(okc))
})
