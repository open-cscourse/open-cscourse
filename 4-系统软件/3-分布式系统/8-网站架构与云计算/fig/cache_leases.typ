// 4.3.8 旁路缓存租约防脏写惊群与有界负载一致性哈希示意图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏 租约防脏写与三大缓存异常防护
  rect((0.0, 0.0), (6.80, 5.65), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((3.40, 5.36), [*旁路缓存租约（Lease）与异常治理*])

  unit(draw, (0.25, 3.16), (6.55, 5.04),
    [*64 位租约令牌封堵并发旧值回填*\ #tiny[步骤一 读者 R1 未命中获颁租约 `#1` 并回源读旧值 `v1`]\ #tiny[步骤二 写者 W1 改主库为 `v2` 并调 `invalidate` 作废 `#1`]\ #tiny[步骤三 R1 迟到持 `#1` 回填 `v1` 因令牌失效而被拒绝]],
    new: true)

  unit(draw, (0.25, 0.28), (3.26, 2.86),
    [*防惊群击穿与防穿透*\ #tiny[冷却期内仅发单张租约]\ #tiny[其余 99 并发等待重试]\ #tiny[空值负缓存配布隆过滤]\ #tiny[拦截不存在键直击主库]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (3.54, 0.28), (6.55, 2.86),
    [*直写图缓存（TAO）*\ #tiny[客户端仅访问缓存代理]\ #tiny[写操作直写主库并广播]\ #tiny[定点失效或刷新从缓存]\ #tiny[保障社交图读己之写]],
    bg: white)

  // 右栏 有界负载一致性哈希与防雪崩
  rect((7.10, 0.0), (13.90, 5.65), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((10.50, 5.36), [*有界负载一致性哈希与防雪崩保护*])

  unit(draw, (7.35, 3.74), (13.65, 5.04),
    [*节点瞬时容量上界 $(1 + epsilon)$ 顺时针溢出*\ #tiny[请求 $L = 400$、节点 $N = 4$、$c = 1.25$，单机上限 `125`]\ #tiny[超热键占 `240` 次时，无界路由令主分片升至 `278` 次过载]],
    bg: amb.lighten(90%), c: amb)

  unit(draw, (7.35, 1.74), (8.75, 3.44),
    [*分片 C1*\ #tiny[常规键]\ #tiny[负载 `52`]\ #tiny[`<= 125`]],
    bg: white)

  unit(draw, (8.98, 1.74), (10.38, 3.44),
    [*分片 C2*\ #tiny[超热原主]\ #tiny[封顶 `125`]\ #tiny[满载溢出]],
    bg: warn.lighten(88%), c: warn)

  unit(draw, (10.61, 1.74), (12.01, 3.44),
    [*分片 C3*\ #tiny[顺延承接]\ #tiny[封顶 `125`]\ #tiny[吸收热点]],
    new: true)

  unit(draw, (12.24, 1.74), (13.65, 3.44),
    [*分片 C4*\ #tiny[二次顺延]\ #tiny[负载 `98`]\ #tiny[`<= 125`]],
    bg: okc.lighten(90%), c: okc)

  line((10.38, 2.59), (10.61, 2.59), stroke: 1.0pt + warn, mark: arrow(warn))
  line((12.01, 2.59), (12.24, 2.59), stroke: 1.0pt + accent, mark: arrow(accent))

  unit(draw, (7.35, 0.28), (13.65, 1.46),
    [*叠加生存期随机抖动（TTL Jitter）防缓存雪崩*\ #tiny[基准过期时间附加随机偏移，打散大批量键同步失效洪峰]],
    bg: okc.lighten(92%), c: okc)
})
