// CIDR 路由聚合、前缀树最长前缀匹配（LPM）与 NAT 五元组转换机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左栏：CIDR 聚合与前缀树最长前缀匹配
  rect((0, 0.10), (7.05, 6.25), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.52, 5.92), anchor: "center", text(fill: accent)[*CIDR 前缀聚合与最长前缀匹配（LPM）*])

  unit(draw, (0.25, 4.55), (3.40, 5.55),
    tiny[*运营商 A 汇聚通告*\ `203.0.0.0/16` -> 口 A\ 聚合二百余个 `/24`],
    new: true, w: 0.8pt)

  unit(draw, (3.65, 4.55), (6.80, 5.55),
    tiny[*迁往运营商 B 子网*\ `203.0.113.0/24` -> 口 B\ 明细前缀覆盖聚合项],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  rect((0.25, 1.48), (6.80, 4.32), radius: 0.08, fill: white, stroke: 0.75pt + ink.lighten(25%))
  content((3.52, 4.04), anchor: "center", tiny[*前缀树逐比特查找目的 IP `203.0.113.45`*])

  unit(draw, (2.35, 3.12), (4.70, 3.74),
    tiny[*根节点 `/`*\ 默认 `0.0.0.0/0` -> P0],
    bg: grey.lighten(35%), c: ink, w: 0.72pt)

  unit(draw, (0.45, 1.98), (3.12, 2.76),
    tiny[*第 16 层命中*\ `203.0.0.0/16` -> 口 A],
    new: true, w: 0.8pt)

  unit(draw, (3.80, 1.62), (6.62, 2.78),
    tiny[*继续下行至第 24 层*\ `203.0.113.0/24` -> 口 B\ *最长匹配胜出选口 B*],
    bg: warn.lighten(91%), c: warn, w: 0.88pt)

  line((3.05, 3.12), (1.95, 2.76), stroke: 0.8pt + ink, mark: arrow(ink))
  line((3.12, 2.37), (3.77, 2.28), stroke: 0.85pt + warn, mark: arrow(warn))
  content((2.05, 3.00), anchor: "east", tiny[高 16 位])
  content((3.46, 2.58), anchor: "center", tiny(text(fill: warn)[第 17..24 位]))

  unit(draw, (0.25, 0.28), (6.80, 1.28),
    tiny[*工程收益* 骨干网靠聚合前缀压缩路由表规模；\
      多比特步长前缀树与硬件 TCAM 实现微秒内线速查表],
    bg: white, c: ink, w: 0.72pt)

  // 右栏：NAT 五元组地址与端口转换
  rect((7.30, 0.10), (W, 6.25), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((10.75, 5.92), anchor: "center", [*网络地址端口转换（NAT）重写与还原*])

  unit(draw, (7.52, 4.55), (9.58, 5.55),
    tiny[*私网主机*\ `192.168.1.10`\ 端口 `51234`],
    bg: white, c: ink, w: 0.78pt)

  unit(draw, (9.90, 4.55), (11.92, 5.55),
    tiny[*NAT 边界网关*\ 公网 IP\ `198.51.100.7`],
    new: true, w: 0.85pt)

  unit(draw, (12.24, 4.55), (13.98, 5.55),
    tiny[*公网服务器*\ `93.184.216.34`\ 端口 `443`],
    bg: white, c: ink, w: 0.78pt)

  line((9.61, 5.20), (9.87, 5.20), stroke: 0.8pt + accent, mark: arrow(accent))
  line((11.95, 5.20), (12.21, 5.20), stroke: 0.8pt + warn, mark: arrow(warn))
  line((12.21, 4.86), (11.95, 4.86), stroke: 0.8pt + ink, mark: arrow(ink))
  line((9.87, 4.86), (9.61, 4.86), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (7.52, 2.98), (13.96, 4.32),
    tiny[*出站重写* 源 `(192.168.1.10, 51234)` 改为\
      公网 `(198.51.100.7, 40001)` 并重算校验和\
      *入站还原* 目的 `(198.51.100.7, 40001)` 还原回内网],
    bg: white, c: accent, w: 0.78pt)

  unit(draw, (7.52, 1.54), (13.96, 2.76),
    tiny[*NAT 映射表（按协议与端口隔离内网多主机）*\
      `TCP 192.168.1.10, 51234 <-> 198.51.100.7, 40001`\
      `TCP 192.168.1.11, 51234 <-> 198.51.100.7, 40002`],
    new: true, w: 0.78pt)

  unit(draw, (7.52, 0.28), (13.96, 1.34),
    tiny[*折中与演进* NAT 跨层改端口并阻碍外网直连；\
      IPv6 凭 128 位地址与 40 字节首部恢复端到端直达],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)
})
