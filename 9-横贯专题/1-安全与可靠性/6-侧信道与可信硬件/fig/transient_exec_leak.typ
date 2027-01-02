// 乱序推测瞬态执行攻击四步泄密流水线（Meltdown 与 Spectre 对比）
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.0), (18.4, 7.6), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)

  boxnode(draw, (0.4, 5.45), (8.9, 7.25),
    small(text(fill: redc)[Meltdown 入口\ 用户态乱序读内核页，抢在异常退休前泄密]),
    bg: red_bg, c: redc)

  boxnode(draw, (9.5, 5.45), (18.0, 7.25),
    small(text(fill: orange)[Spectre 入口\ 训练分支预测器或 BTB，绕过边界检查越界读]),
    bg: orange_bg, c: orange)

  line((4.65, 5.45), (4.65, 4.75), stroke: 0.85pt + redc, mark: arrow(redc))
  line((13.75, 5.45), (13.75, 4.75), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (0.4, 2.2), (4.4, 4.65),
    small(text(fill: blue)[1. 瞬态取密\ 读入秘密字节 `s`\ 至重命名寄存器]),
    bg: blue_bg, c: blue)
  line((4.4, 3.42), (4.95, 3.42), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (4.95, 2.2), (9.05, 4.65),
    small(text(fill: orange)[2. 编码缓存足迹\ 加载 `probe[s*64]`\ 拉入片上缓存]),
    bg: orange_bg, c: orange)
  line((9.05, 3.42), (9.6, 3.42), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (9.6, 2.2), (13.6, 4.65),
    small(text(fill: slate)[3. ROB 架构回滚\ 作废寄存器修改\ 缓存行状态保留]),
    bg: white, c: slate)
  line((13.6, 3.42), (14.15, 3.42), stroke: 0.85pt + redc, mark: arrow(redc))

  boxnode(draw, (14.15, 2.2), (18.0, 4.65),
    small(text(fill: redc)[4. 计时还原\ 扫描 256 探测槽\ 命中槽即字节 `s`]),
    bg: red_bg, c: redc)

  boxnode(draw, (0.4, 0.35), (18.0, 1.65),
    small(text(fill: ink)[ISA 回滚零架构副作用，但缓存层仍留约 72 ns（216 周期）延迟差]),
    bg: white, c: accent)
})
