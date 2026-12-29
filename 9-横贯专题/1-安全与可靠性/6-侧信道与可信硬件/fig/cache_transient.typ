// 9.1.6 共享组相联缓存时序侧信道（Prime+Probe / Flush+Reload）与乱序瞬态执行泄密机理图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.00

  // 第一行 Prime+Probe
  rect((0, 5.18), (W, 6.86), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink)
  content((W / 2, 6.58), anchor: "center",
    small(text(fill: accent)[*Prime+Probe 组冲突侧信道（无需共享虚拟内存页，可跨同宿主机不同虚拟机）*]))

  unit(draw, (0.24, 5.36), (3.44, 6.32),
    tiny[*1. 预填充 Prime*\ 读自身 W 个同组地址\ 填满目标缓存组全部路], bg: accent.lighten(88%), c: accent)
  unit(draw, (3.78, 5.36), (6.98, 6.32),
    tiny[*2. 受害者运行*\ 秘密相关访存落入同组\ 替换驱逐攻击者某一路], bg: warn.lighten(90%), c: warn)
  unit(draw, (7.32, 5.36), (10.52, 6.32),
    tiny[*3. 探测 Probe*\ 重读自身 W 路并计时\ 约 84ns 缺失表明被碰], bg: gold.lighten(88%), c: gold)
  unit(draw, (10.86, 5.36), (13.76, 6.32),
    tiny[*组粒度空间分辨率*\ 观测受害者访问了哪组\ 无需任何共享物理页帧], bg: white, c: ink)
  line((3.44, 5.84), (3.78, 5.84), stroke: 0.75pt + ink, mark: arrow(ink))
  line((6.98, 5.84), (7.32, 5.84), stroke: 0.75pt + ink, mark: arrow(ink))
  line((10.52, 5.84), (10.86, 5.84), stroke: 0.75pt + ink, mark: arrow(ink))

  // 第二行 Flush+Reload
  rect((0, 3.34), (W, 5.02), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink)
  content((W / 2, 4.74), anchor: "center",
    small(text(fill: ok)[*Flush+Reload 单缓存行侧信道（依托共享只读库页或共享探测数组加 clflush）*]))

  unit(draw, (0.24, 3.52), (3.44, 4.48),
    tiny[*1. 刷出 Flush*\ 对 256 条共享探测行\ 执行 `clflush` 逐出缓存], bg: ok.lighten(88%), c: ok)
  unit(draw, (3.78, 3.52), (6.98, 4.48),
    tiny[*2. 受害者触发*\ 以秘密字节 k 为下标\ 访问 `probe[k * 64]`], bg: warn.lighten(90%), c: warn)
  unit(draw, (7.32, 3.52), (10.52, 4.48),
    tiny[*3. 重载 Reload*\ 逐项测 256 行重载耗时\ 唯一约 4ns 命中即字节 k], bg: gold.lighten(88%), c: gold)
  unit(draw, (10.86, 3.52), (13.76, 4.48),
    tiny[*64B 行级高信噪比*\ 255 项约 84ns 主存缺失\ 仅秘密项 `k` 极速命中], bg: white, c: ink)
  line((3.44, 4.00), (3.78, 4.00), stroke: 0.75pt + ink, mark: arrow(ink))
  line((6.98, 4.00), (7.32, 4.00), stroke: 0.75pt + ink, mark: arrow(ink))
  line((10.52, 4.00), (10.86, 4.00), stroke: 0.75pt + ink, mark: arrow(ink))

  // 第三行 瞬态执行（Meltdown / Spectre）微结构泄密流水线
  rect((0, 0.08), (W, 3.18), radius: 0.12, fill: warn.lighten(95%), stroke: 0.85pt + warn)
  content((W / 2, 2.90), anchor: "center",
    small(text(fill: warn)[*乱序推测瞬态执行攻击（Spectre 误预测越界 / Meltdown 越权异常延迟退休）四步泄密*]))

  let steps = (
    (0.24, 3.34, [*① 诱导推测窗口*],
      [诱导分支预测器误判边界\ 或越权读内核页尚未退休\ ROB 等待慢速主存返回], accent.lighten(90%), accent),
    (3.72, 6.82, [*② 瞬态越界取密*],
      [推测路径越界读取机密值\ `s = mem[oob_idx]`\ 暂存物理重命名寄存器], warn.lighten(88%), warn),
    (7.20, 10.30, [*③ 编码入缓存行*],
      [年轻瞬态微指令继续发射\ 加载 `probe[s * 64]`\ 将第 s 条行拉入数据缓存], gold.lighten(88%), gold),
    (10.68, 13.76, [*④ 回滚与缓存残留*],
      [ROB 退休检出误测或异常\ 清空寄存器恢复 ISA 状态\ *缓存未回滚*被计时读出], ok.lighten(88%), ok),
  )

  for (i, (x0, x1, stitle, sdesc, sbg, scol)) in steps.enumerate() {
    unit(draw, (x0, 0.88), (x1, 2.58),
      align(center)[#small(text(fill: scol)[#stitle]) \ #v(2pt) #tiny(sdesc)],
      bg: sbg, c: scol, w: 0.85pt)
    if i < 3 {
      line((x1 + 0.03, 1.73), (steps.at(i + 1).at(0) - 0.03, 1.73), stroke: 0.85pt + ink, mark: arrow(ink))
    }
  }

  unit(draw, (0.24, 0.22), (13.76, 0.72),
    tiny[*微结构根源*  指令集架构（ISA）仅回滚架构寄存器与主存提交，推测路径修改的缓存行目录滞留在回滚契约之外],
    bg: white, c: warn, w: 0.7pt)
})
