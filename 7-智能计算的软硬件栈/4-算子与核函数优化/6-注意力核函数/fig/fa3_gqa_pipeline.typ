// FA-2 到 FA-3 的异步双路乒乓流水演进与 GQA 头组打包抬升算术强度示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  // 左侧 FA-2 串行 vs FA-3 角色分化双路乒乓重叠（宽 7.15 cm）
  rect((0, 0.55), (7.15, 6.45), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.575, 6.10), anchor: "center", text(fill: accent)[*FA-2 同步流水演进至 FA-3 异步乒乓重叠*])

  unit(draw, (0.26, 4.55), (6.89, 5.70),
    tiny[*FA-2 同一线程束组串行交替（硬件单元互等）*\ 张量核心算 $Q K^top$ $->$ 多功能单元算指数重缩放\ 算指数期间张量核心空转，随后再接力算 $P V$],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (0.26, 3.30), (6.89, 4.35),
    tiny[*FA-3 生产者线程束（异步搬运与计算解耦）*\ 驱动张量内存加速器（TMA）与满空事务屏障\ 异步预取下一块 $K, V$ 填入片上环形共享内存],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (0.26, 2.08), (3.46, 3.10),
    tiny[*消费者组一（甲拍）*\ 占张量核心算矩阵乘],
    new: true, w: 0.8pt)
  unit(draw, (3.69, 2.08), (6.89, 3.10),
    tiny[*消费者组一（乙拍）*\ 算指数与在线重缩放],
    bg: warn.lighten(91%), c: warn, w: 0.75pt)

  unit(draw, (0.26, 0.82), (3.46, 1.84),
    tiny[*消费者组二（甲拍）*\ 同步算指数与重缩放],
    bg: warn.lighten(91%), c: warn, w: 0.75pt)
  unit(draw, (3.69, 0.82), (6.89, 1.84),
    tiny[*消费者组二（乙拍）*\ 接力占满张量核心],
    new: true, w: 0.8pt)

  // 右侧 GQA 头组打包（宽 6.65 cm）
  let dx = 7.45
  rect((dx, 0.55), (W, 6.45), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((dx + 3.325, 6.10), anchor: "center", [*分组查询注意力（GQA）头组打包*])

  unit(draw, (dx + 0.26, 3.88), (dx + 6.39, 5.70),
    tiny[*未打包逐头解码（退化为访存受限向量乘）*\ 同组 $G$ 个查询头各自算 $1 times d$ 乘 $d times B_c$\ 同一块键值缓存被重复读取 $G$ 次\ 算术强度约 $1$ FLOP/Byte，张量核心闲置],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  line((dx + 3.325, 3.88), (dx + 3.325, 3.25), stroke: 0.85pt + accent, mark: arrow(accent))
  content((dx + 3.45, 3.56), anchor: "west", tiny(text(fill: accent)[按共享键值组折叠查询头]))

  unit(draw, (dx + 0.26, 0.82), (dx + 6.39, 3.25),
    tiny[*同组 $G$ 个查询头打包进矩阵行维度*\ 把共享同一键值头的 $G$ 个查询拼成 $G times d$ 块\ 单次读取键值块 $K_j, V_j$ 完成 $(G times d) times (d times B_c)$\ 升级为张量核心矩阵乘，算术强度提升近 $G$ 倍],
    new: true, w: 0.85pt)

  content((W / 2, 0.18), anchor: "center",
    small[FA-3 借双消费者组乒乓重叠隐藏指数开销；GQA 头组打包把解码向量乘抬升为张量核心矩阵乘])
})
