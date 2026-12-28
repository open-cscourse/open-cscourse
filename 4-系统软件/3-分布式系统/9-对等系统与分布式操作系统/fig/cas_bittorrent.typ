// 4.3.9 图 4 内容寻址 Merkle DAG、BitTorrent 博弈激励与分层 CDN 架构。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏 0.0 .. 6.85, 高 6.50
  rect((0.0, 0.0), (6.85, 6.50), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((3.42, 6.20), [#small[*A. 内容寻址存储与 BitTorrent 激励*]])

  unit(draw, (1.45, 4.96), (5.40, 5.88),
    [#tiny[*根内容标识 CID* `H(H1 | H2)`]\ #tiny[防篡改自校验与跨目录重复块去重]],
    new: true)

  unit(draw, (0.25, 3.68), (3.25, 4.60),
    [#tiny[*数据块 B1* `SHA256(B1)`]\ #tiny[可从任意对等方多源拉取]],
    bg: white)

  unit(draw, (3.60, 3.68), (6.60, 4.60),
    [#tiny[*数据块 B2* `SHA256(B2)`]\ #tiny[哈希失配即刻丢弃防投毒]],
    bg: white)

  line((2.75, 4.96), (1.80, 4.60), stroke: 0.8pt + accent, mark: arrow(accent))
  line((4.10, 4.96), (5.05, 4.60), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.25, 1.82), (3.28, 3.44),
    [#tiny[*稀缺优先 Rarest-First*]\ #tiny[启动随机首块速获筹码]\ #tiny[稳态优先拉全群最少块]\ #tiny[防初种离线致末块饿死]],
    bg: amb.lighten(90%), c: amb)

  unit(draw, (3.55, 1.82), (6.60, 3.44),
    [#tiny[*一报还一报 Tit-for-Tat*]\ #tiny[每 10 秒畅通回传前 4 名]\ #tiny[每 30 秒轮换 1 乐观槽]\ #tiny[发掘快邻并扼制搭便车]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (0.25, 0.22), (6.60, 1.56),
    [#tiny[*收尾模式 Endgame*]\ #tiny[仅剩最后数块时向全连接伙伴广播请求]\ #tiny[首个数据块到达即发取消报文，消解长尾停顿]],
    bg: white)

  // 右栏 7.15 .. 14.00, 高 6.50
  rect((7.15, 0.0), (14.00, 6.50), radius: 0.12, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((10.57, 6.20), [#small[*B. 托管式 CDN 边缘路由与回源屏蔽*]])

  unit(draw, (7.38, 4.72), (10.42, 5.88),
    [#tiny[*GeoDNS / ECS 调度*]\ #tiny[按客户端子网与健康度]\ #tiny[解析至就近低负载边缘]],
    bg: white)

  unit(draw, (10.68, 4.72), (13.77, 5.88),
    [#tiny[*BGP 任播 Anycast*]\ #tiny[多地域宣告同一虚拟 IP]\ #tiny[按最短自治域路径收敛]],
    new: true)

  unit(draw, (7.38, 3.12), (13.77, 4.44),
    [#tiny[*全球城域边缘节点 Edge PoPs*]\ #tiny[就近终止 TLS 并缓存静态热块，命中率常超 `90%`]\ #tiny[并发未命中执行请求合并，仅向上游发单次回源]],
    bg: okc.lighten(90%), c: okc)

  line((10.57, 3.12), (10.57, 2.74), stroke: 0.9pt + accent, mark: arrow(accent))

  unit(draw, (7.38, 1.66), (13.77, 2.74),
    [#tiny[*区域二级回源护盾 L2 Origin Shield*]\ #tiny[汇聚多城域未命中流量，二次拦截长尾冷对象]],
    bg: amb.lighten(90%), c: amb)

  line((10.57, 1.66), (10.57, 1.28), stroke: 0.9pt + ink, mark: arrow(ink))

  unit(draw, (7.38, 0.22), (13.77, 1.28),
    [#tiny[*中心源站存储与业务集群 Origin*]\ #tiny[免受突发洪峰直接冲击，衔接第 4.3.8 节云底座]],
    bg: white)
})
