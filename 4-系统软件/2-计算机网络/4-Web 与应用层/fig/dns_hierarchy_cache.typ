// 4.2.4 DNS 三级树状授权架构、递归与迭代协同查询及 TTL 缓存截断图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 递归与迭代协同解析流程 (0 .. 7.82)
  rect((0, 0.10), (7.82, 5.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.91, 5.66), anchor: "center", [*DNS 三级树状授权与递归迭代协同解析*])

  // 客户端存根解析器
  unit(draw, (0.20, 3.88), (2.14, 5.20),
    tiny[*客户端主机*\ 浏览器与系统\ 存根解析器],
    bg: white, c: ink)

  // 左下补充说明框（窄框置于客户端正下方，不遮挡右侧连线）
  unit(draw, (0.20, 0.36), (2.34, 2.52),
    tiny[*CNAME 间接层*\ `www.shop.edu`\ 别名指向调度域\ `shop.cdn.net`\ 迁移免改客户端],
    bg: white, c: accent)

  // 本地递归解析器
  unit(draw, (2.68, 1.92), (4.58, 4.18),
    tiny[*本地递归解析器*\ 运营商公共节点\ 代客追踪授权链\ 维护共享缓存池],
    new: true, w: 0.9pt)

  // 右侧三级权威树 (5.64 .. 7.62)
  unit(draw, (5.64, 4.30), (7.62, 5.30),
    tiny[*根域名服务器*\ `.` 任播镜像群\ 引荐 `.edu` 域],
    bg: warn.lighten(90%), c: warn)

  unit(draw, (5.64, 2.56), (7.62, 3.66),
    tiny[*顶级域服务器*\ `.edu` TLD 群\ 引荐权威 `NS`],
    bg: purple.lighten(92%), c: purple)

  unit(draw, (5.64, 0.36), (7.62, 1.86),
    tiny[*权威域名服务器*\ `school.edu`\ 回 `CNAME` 别名\ 或 `A / AAAA`],
    bg: okcol.lighten(90%), c: okcol)

  // 1 递归请求与 8 递归响应
  line((2.14, 4.66), (3.42, 4.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((2.92, 4.74), anchor: "center", tiny[① 递归问])
  line((2.68, 3.44), (1.28, 3.88), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((1.72, 3.32), anchor: "center", tiny(text(fill: okcol)[⑧ 最终 IP]))

  // 2/3 根迭代
  line((4.58, 3.92), (5.64, 4.86), stroke: 0.8pt + warn, mark: arrow(warn))
  content((4.96, 4.72), anchor: "center", tiny(text(fill: warn)[②]))
  line((5.64, 4.52), (4.58, 3.62), stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"), mark: arrow(warn))
  content((5.28, 3.92), anchor: "center", tiny(text(fill: warn)[③ `NS`]))

  // 4/5 TLD 迭代
  line((4.58, 3.26), (5.64, 3.26), stroke: 0.8pt + purple, mark: arrow(purple))
  content((5.11, 3.48), anchor: "center", tiny(text(fill: purple)[④ 迭代]))
  line((5.64, 2.94), (4.58, 2.94), stroke: (paint: purple, thickness: 0.75pt, dash: "dashed"), mark: arrow(purple))
  content((5.11, 2.70), anchor: "center", tiny(text(fill: purple)[⑤ `NS`]))

  // 6/7 权威迭代
  line((4.58, 2.46), (5.64, 1.48), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((5.26, 2.16), anchor: "center", tiny(text(fill: okcol)[⑥]))
  line((5.64, 1.04), (3.85, 1.92), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((4.35, 1.16), anchor: "center", tiny(text(fill: okcol)[⑦ `A` 记录]))

  // 右栏 资源记录、多级 TTL 缓存与就近引流 (8.05 .. 14.18)
  rect((8.05, 0.10), (W, 5.95), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((11.11, 5.66), anchor: "center", [*核心资源记录、TTL 缓存与就近引流*])

  unit(draw, (8.25, 4.02), (13.98, 5.32),
    tiny[*核心资源记录（Resource Record）分工*\
      `A / AAAA` 映射 `32` 位 IPv4 或 `128` 位 IPv6 地址\
      `CNAME` 将业务别名映射到另一规范域名间接层\
      `NS / MX` 指明子域授权服务器或邮件交换主机],
    new: true)

  unit(draw, (8.25, 2.18), (13.98, 3.80),
    tiny[*基于生存时间（TTL）的多级缓存截断效应*\
      浏览器缓存 $->$ 系统缓存 $->$ 本地递归解析器缓存\
      顶级域 `NS` 记录 `TTL` 常达 `48 h`，常规查询直接\
      跳过根与 TLD；命中权威缓存时解析压至 `1 ms` 内\
      权衡代价为 IP 变更在 `TTL` 窗口期内新旧并存],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (8.25, 0.34), (13.98, 1.96),
    tiny[*任播（Anycast）与智能 DNS 拓扑就近引流*\
      *任播* 多地集群宣告同一 IP，BGP 路由进最近站点\
      *智能 DNS* 按解析器或客户端子网返回同城同网\
      边缘 CDN 节点 IP，削减首包跨地域往返延迟],
    bg: white, c: purple)
})
