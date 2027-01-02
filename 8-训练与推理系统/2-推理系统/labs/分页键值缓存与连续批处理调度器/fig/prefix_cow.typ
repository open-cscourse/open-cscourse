// Fig 2: Chained prefix caching and Copy-on-Write refcounting.
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.4

  // Top: prefix sharing
  rect((0, 3.55), (W, 6.45), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((W / 2, 6.12), anchor: "center", text(fill: accent)[*1. 链式哈希前缀缓存（Prefix Caching）与零拷贝共享*])

  unit(draw, (0.35, 5.05), (2.75, 5.75), tiny[*Req A 块表*\ `[P0, P1, P4]`], bg: white, c: accent, w: 0.75pt)
  unit(draw, (0.35, 3.85), (2.75, 4.55), tiny[*Req B 块表*\ `[P0, P1, P5]`], bg: white, c: ok, w: 0.75pt)

  unit(draw, (3.85, 4.55), (6.80, 5.55),
    tiny[*`P0`（系统前缀 0）*\ `H0 = hash(ROOT, b0)`\ `ref = 2`（共享）],
    bg: accent.lighten(84%), c: accent, w: 0.85pt)
  unit(draw, (7.40, 4.55), (10.35, 5.55),
    tiny[*`P1`（系统前缀 1）*\ `H1 = hash(H0, b1)`\ `ref = 2`（共享）],
    bg: accent.lighten(84%), c: accent, w: 0.85pt)

  unit(draw, (11.15, 5.05), (14.05, 5.78),
    tiny[*私有块 `P4`（Req A）*\ `ref = 1`], bg: white, c: accent, w: 0.75pt)
  unit(draw, (11.15, 3.85), (14.05, 4.58),
    tiny[*私有块 `P5`（Req B）*\ `ref = 1`], bg: white, c: ok, w: 0.75pt)

  line((2.75, 5.40), (3.85, 5.20), stroke: 0.8pt + accent, mark: arrow(accent))
  line((2.75, 4.20), (3.85, 4.85), stroke: 0.8pt + ok, mark: arrow(ok))
  line((6.80, 5.05), (7.40, 5.05), stroke: 0.8pt + ink, mark: arrow(ink))
  line((10.35, 5.25), (11.15, 5.40), stroke: 0.8pt + accent, mark: arrow(accent))
  line((10.35, 4.80), (11.15, 4.22), stroke: 0.8pt + ok, mark: arrow(ok))

  // Bottom-left: COW
  rect((0, 0.70), (9.30, 3.20), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(96%))
  content((4.65, 2.86), anchor: "center", text(fill: warn)[*2. 写时复制（COW）：修改共享块时隔离*])

  unit(draw, (0.35, 1.05), (2.75, 2.40),
    tiny[*触发条件*\ Req B 写 `P2`\ 检测到 `ref = 2`],
    bg: white, c: warn, w: 0.75pt)
  unit(draw, (3.40, 1.05), (6.10, 2.40),
    tiny[*`copy_on_write()`*\ 1. 分配 `P6 (ref=1)`\ 2. 复制词元与 KV\ 3. `P2` 降至 `ref=1`],
    bg: warn.lighten(88%), c: warn, w: 0.8pt)
  unit(draw, (6.75, 1.05), (8.95, 2.40),
    tiny[*隔离结果*\ Req A 读 `P2`\ Req B 写 `P6`\ 互不污染],
    bg: white, c: ok, w: 0.75pt)

  line((2.75, 1.72), (3.40, 1.72), stroke: 0.8pt + warn, mark: arrow(warn))
  line((6.10, 1.72), (6.75, 1.72), stroke: 0.8pt + ok, mark: arrow(ok))

  // Bottom-right: LRU cache
  rect((9.65, 0.70), (W, 3.20), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(45%))
  content((12.02, 2.86), anchor: "center", text(fill: ink)[*3. `ref=0` LRU 缓存*])
  unit(draw, (9.95, 1.05), (14.10, 2.40),
    tiny[*`evictable_cache`*\ 满块 `ref` 归零后暂留\ 供后续命中；缺块时\ 按 LRU 驱逐回收],
    bg: white, c: ink, w: 0.75pt)

  content((W / 2, 0.26), anchor: "center",
    small[链式哈希保障因果前缀一致，引用计数驱动 COW 隔离与零拷贝复用])
})
