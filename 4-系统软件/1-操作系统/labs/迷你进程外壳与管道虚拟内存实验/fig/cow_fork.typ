// 图 4：fork() 写时复制（COW）只读共享与写异常物理帧分裂过程。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半区：fork 后共享阶段
  rect((0.1, 0.95), (6.8, 5.85), radius: 0.14, fill: accent.lighten(96%), stroke: 0.85pt + accent)
  content((3.45, 5.50), anchor: "center", text(fill: accent)[*阶段 A：`fork()` 后只读共享*])

  unit(draw, (0.35, 4.05), (3.30, 5.05),
    [*父进程 PTE*\ #tiny[`PFN=5`, `W=0`, `COW=1`]],
    bg: white, c: accent, w: 0.8pt)
  unit(draw, (3.60, 4.05), (6.55, 5.05),
    [*子进程 PTE*\ #tiny[`PFN=5`, `W=0`, `COW=1`]],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (1.15, 1.35), (5.75, 2.65),
    [*物理帧 `PFN=5`（共享）*\ #tiny[`refcount = 2`；零物理拷贝]],
    new: true, w: 0.9pt)

  line((1.82, 4.05), (2.75, 2.65), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.08, 4.05), (4.15, 2.65), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.45, 3.38), anchor: "center", tiny[刷新父进程旧可写 TLB])

  // 中间触发箭头
  line((6.85, 3.40), (7.75, 3.40), stroke: 1.0pt + warn, mark: arrow(warn))
  content((7.30, 4.02), anchor: "center", text(fill: warn, size: 7.2pt)[*子写*])
  content((7.30, 2.85), anchor: "center", text(fill: warn, size: 6.9pt)[保护异常])

  // 右半区：写异常后分裂阶段
  let rx = 7.8
  rect((rx, 0.95), (14.7, 5.85), radius: 0.14, fill: warn.lighten(96%), stroke: 0.85pt + warn)
  content((rx + 3.45, 5.50), anchor: "center", text(fill: warn)[*阶段 B：写异常后私有分裂*])

  unit(draw, (rx + 0.25, 4.05), (rx + 3.25, 5.05),
    [*父进程 PTE*\ #tiny[`PFN=5`, `W=0`, `COW=1`]],
    bg: white, c: accent, w: 0.8pt)
  unit(draw, (rx + 3.65, 4.05), (rx + 6.65, 5.05),
    [*子进程 PTE*\ #tiny[`PFN=9`, `W=1`, `COW=0`]],
    bg: ok.lighten(90%), c: ok, w: 0.85pt)

  unit(draw, (rx + 0.25, 1.35), (rx + 3.25, 2.65),
    [*物理帧 `PFN=5`*\ #tiny[`refcount = 1`]],
    bg: white, c: accent, w: 0.85pt)
  unit(draw, (rx + 3.65, 1.35), (rx + 6.65, 2.65),
    [*新帧 `PFN=9`*\ #tiny[`refcount = 1`，私有可写]],
    bg: ok.lighten(90%), c: ok, w: 0.9pt)

  line((rx + 1.75, 4.05), (rx + 1.75, 2.65), stroke: 0.85pt + accent, mark: arrow(accent))
  line((rx + 5.15, 4.05), (rx + 5.15, 2.65), stroke: 0.9pt + ok, mark: arrow(ok))
  line((rx + 3.25, 2.00), (rx + 3.65, 2.00), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((rx + 3.45, 3.30), anchor: "center", text(fill: warn, size: 7.0pt)[4 KiB 复制])

  // 底部结论
  content((7.40, 0.42), anchor: "center",
    small[若后续父进程写入 `PFN=5`，因 `refcount` 已降为 1，内核直接原地恢复可写而免去二次拷贝])
})
