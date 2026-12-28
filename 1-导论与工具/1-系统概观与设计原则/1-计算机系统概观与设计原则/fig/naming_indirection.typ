// 计算机系统三大基本物理原语与多层命名晚绑定间接寻址机制图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 上半部：三大基本物理原语
  rect((0, 4.45), (W, 6.10), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((W / 2, 5.75), anchor: "center", [*一切计算机与智能集群皆由三类基本物理原语组合而成*])

  unit(draw, (0.28, 4.62), (4.42, 5.46),
    tiny[*解释器（Interpreter）*\ 取指并变换状态（CPU、GPU）],
    new: true, w: 0.8pt)

  unit(draw, (5.03, 4.62), (9.17, 5.46),
    tiny[*存储器（Memory）*\ 跨时间保持状态（缓存、主存）],
    bg: white, c: ink, w: 0.78pt)

  unit(draw, (9.78, 4.62), (13.92, 5.46),
    tiny[*通信链路（Link）*\ 跨空间传递信息（总线、网络）],
    bg: white, c: ink, w: 0.78pt)

  line((4.45, 5.04), (5.00, 5.04), stroke: 0.8pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.68))
  line((9.20, 5.04), (9.75, 5.04), stroke: 0.8pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.68))

  // 下半部：命名、晚绑定间接层与旁路快表
  rect((0, 0.58), (W, 4.20), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((W / 2, 3.85), anchor: "center", text(fill: accent)[*多层命名、晚绑定间接表与旁路快表（透明热迁移与写时复制）*])

  unit(draw, (0.25, 2.02), (3.10, 3.48),
    tiny[*上层模块调用者*\ 持稳定逻辑名称\ `"layer0.wq"`\ 迁移后代码零改动],
    bg: white, c: ink, w: 0.78pt)

  unit(draw, (3.65, 2.02), (6.70, 3.48),
    tiny[*名称目录（至句柄）*\ `"layer0.wq" -> h1`\ `"fork.wq" -> h2`\ 多名可写时复制共享],
    bg: white, c: accent, w: 0.78pt)

  unit(draw, (7.25, 2.02), (10.35, 3.48),
    tiny[*间接表（至物理槽）*\ 运行期晚绑定重映射\ `h1` 原指旧物理槽\ 迁移后改指新物理槽],
    new: true, w: 0.82pt)

  unit(draw, (10.90, 2.52), (13.95, 3.50),
    tiny[*原槽位 `gpu0_slot2`*\ 迁移后释放归还空闲池],
    bg: grey.lighten(30%), c: ink.lighten(45%), w: 0.7pt)

  unit(draw, (10.90, 1.34), (13.95, 2.34),
    tiny[*新槽位 `gpu1_slot99`*\ 存放实际权重张量数据],
    new: true, w: 0.85pt)

  line((3.13, 2.75), (3.62, 2.75), stroke: 0.8pt + ink, mark: arrow(ink))
  line((6.73, 2.75), (7.22, 2.75), stroke: 0.8pt + accent, mark: arrow(accent))
  line((10.38, 3.00), (10.87, 3.00), stroke: (paint: ink.lighten(45%), thickness: 0.7pt, dash: "dashed"), mark: arrow(ink.lighten(45%)))
  line((10.38, 2.48), (10.87, 1.88), stroke: 0.9pt + accent, mark: arrow(accent))

  // 底部旁路快表
  unit(draw, (1.85, 0.76), (10.35, 1.66),
    tiny[*旁路快表缓存（如地址转换快表 TLB、域名缓存）*\ 命中时跳过多级查表直达 `gpu1_slot99`，底层迁移改表时同步触发快表失效],
    bg: warn.lighten(93%), c: warn, w: 0.78pt)

  line((1.65, 2.02), (1.85, 1.21), stroke: 0.75pt + warn, mark: arrow(warn))
  line((10.35, 1.21), (10.90, 1.68), stroke: 0.75pt + warn, mark: arrow(warn))

  content((W / 2, 0.18), anchor: "center",
    small[增加一层间接让“用什么名字”与“放哪块硬件”解耦，配合旁路快表兼顾虚拟化弹性与低延迟])
})
