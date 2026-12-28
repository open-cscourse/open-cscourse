// 4.2.4 反向代理、边缘 CDN 条件缓存校验与中间盒协议僵化机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 边缘 CDN 分层缓存、304 校验与反向代理 (0 .. 7.50)
  rect((0, 0.10), (7.50, 5.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.75, 5.66), anchor: "center", [*全球边缘 CDN 条件缓存与源站反向代理*])

  unit(draw, (0.22, 4.18), (2.22, 5.26),
    tiny[*终端浏览器*\ 本地 `max-age`\ 保鲜期直接命中],
    bg: white, c: ink)

  unit(draw, (2.68, 4.18), (4.92, 5.26),
    tiny[*边缘 CDN 节点*\ 同城运营商 PoP\ 拦截约九成读流量],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (5.36, 4.18), (7.30, 5.26),
    tiny[*源站反向代理*\ TLS 卸载与路由\ 限流与连接池],
    new: true)

  line((2.22, 4.86), (2.68, 4.86), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((2.68, 4.54), (2.22, 4.54), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((4.92, 4.86), (5.36, 4.86), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.36, 4.54), (4.92, 4.54), stroke: 0.8pt + accent, mark: arrow(accent))

  // 条件请求 ETag / 304 Not Modified 时序闭环
  unit(draw, (0.22, 1.90), (7.30, 3.92),
    tiny[*HTTP 分层缓存保鲜与 `ETag` 条件校验省带宽闭环*\
      ① 首次响应附带保鲜期 `max-age=3600` 与指纹 `ETag: "v5"`\
      ② 保鲜期内直接返回本地或边缘副本，免除跨洲回源往返\
      ③ 期满发 `If-None-Match: "v5"` 校验；源站未变仅回空体\
      状态码 `304 Not Modified` 续期，省去全量响应体传输],
    bg: white, c: accent)

  // 正向代理 vs 反向代理职责区分
  unit(draw, (0.22, 0.30), (7.30, 1.68),
    tiny[*正向代理对比反向代理架构边界*\
      *正向代理* 代表客户端出境访问公网（隐藏客户端与审计）\
      *反向代理* 代表服务端集群迎客（隐藏拓扑、分流与熔断）],
    bg: purple.lighten(93%), c: purple)

  // 右栏 网络中间盒引发协议僵化与 QUIC 突围 (7.74 .. 14.18)
  rect((7.74, 0.10), (W, 5.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.96, 5.66), anchor: "center", [*中间盒协议僵化与 QUIC 加密突围*])

  unit(draw, (7.94, 3.76), (13.98, 5.28),
    tiny[*公网中间盒（NAT / 防火墙 / 透明代理）*\
      硬化芯片深度窥探传输层报头，引发*协议僵化*\
      ✖ 拦截丢弃非 TCP/UDP 的新内核 IP 传输协议号\
      ✖ 剥离未知 TCP 首部选项或僵化校验序列号状态],
    bg: warn.lighten(90%), c: warn)

  line((10.96, 3.76), (10.96, 3.30), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((11.12, 3.53), anchor: "west", tiny(text(fill: okcol)[架构反制与突围]))

  // QUIC 包封装层次示意框
  rect((7.94, 0.30), (13.98, 3.26), radius: 0.10, fill: okcol.lighten(92%), stroke: 0.85pt + okcol)
  content((10.96, 2.98), anchor: "center", tiny(text(fill: okcol)[*QUIC 借 UDP 外壳与全面加密夺回演进权*]))

  unit(draw, (8.14, 1.98), (9.60, 2.66), tiny[IP + UDP\ 标准报头], bg: white, c: ink)
  unit(draw, (9.68, 1.98), (11.24, 2.66), tiny[公开短头\ `Conn ID`], new: true)
  unit(draw, (11.32, 1.98), (13.78, 2.66), tiny[*TLS 1.3 密文区*\ 包号 + 确认 + 流帧], bg: okcol.lighten(82%), c: okcol)

  content((10.96, 1.12), anchor: "center",
    align(center, tiny[
      ① 封装在全网默认放行的 UDP 载荷内穿透 NAT 防火墙\
      ② 控制帧与包序号全加密，彻底杜绝中间盒窥探篡改\
      ③ 运行在进程用户态，随应用更新升级无需等系统内核]))
})
