// DRAM 存储体核心命令时序对比与主流代际标准设计取舍图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.0

  // 上半部：三类访存场景的命令与时序时间轴
  rect((0, 2.75), (W, 6.25), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((W / 2, 5.92), anchor: "center", [*存储体三类访存状态的命令序列与关键时序约束（从请求就绪至首笔数据到达）*])

  // 1. 行命中 Row Hit
  content((1.45, 5.25), anchor: "center", tiny(text(fill: okcol)[*行命中*\ （Row Hit）]))
  unit(draw, (2.75, 4.98), (3.65, 5.52), tiny[`RD`], bg: okcol.lighten(88%), c: okcol, w: 0.8pt)
  line((3.65, 5.25), (5.55, 5.25), stroke: 0.85pt + okcol, mark: (start: "stealth", end: "stealth", fill: okcol, scale: 0.65))
  content((4.60, 5.46), anchor: "center", tiny(text(fill: okcol)[`tCL`]))
  unit(draw, (5.55, 4.98), (7.35, 5.52), tiny[*数据突发*], bg: okcol.lighten(82%), c: okcol, w: 0.8pt)
  content((10.80, 5.25), anchor: "center", tiny[目标行已在行缓冲，延迟最低（仅 `tCL`）])

  // 2. 行关闭 Row Closed
  content((1.45, 4.30), anchor: "center", tiny(text(fill: accent)[*行关闭*\ （Row Closed）]))
  unit(draw, (2.75, 4.03), (3.65, 4.57), tiny[`ACT`], new: true, w: 0.8pt)
  line((3.65, 4.30), (5.55, 4.30), stroke: 0.85pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))
  content((4.60, 4.51), anchor: "center", tiny(text(fill: accent)[`tRCD`]))
  unit(draw, (5.55, 4.03), (6.45, 4.57), tiny[`RD`], new: true, w: 0.8pt)
  line((6.45, 4.30), (8.35, 4.30), stroke: 0.85pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))
  content((7.40, 4.51), anchor: "center", tiny(text(fill: accent)[`tCL`]))
  unit(draw, (8.35, 4.03), (10.15, 4.57), tiny[*数据突发*], new: true, w: 0.8pt)
  content((12.15, 4.30), anchor: "center", tiny[位线已预充，耗时 `tRCD` 加 `tCL`])

  // 3. 行冲突 Row Conflict
  content((1.45, 3.35), anchor: "center", tiny(text(fill: warn)[*行冲突*\ （Row Conflict）]))
  unit(draw, (2.75, 3.08), (3.65, 3.62), tiny[`PRE`], bg: warn.lighten(90%), c: warn, w: 0.8pt)
  line((3.65, 3.35), (5.45, 3.35), stroke: 0.85pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.65))
  content((4.55, 3.56), anchor: "center", tiny(text(fill: warn)[`tRP`]))
  unit(draw, (5.45, 3.08), (6.35, 3.62), tiny[`ACT`], bg: warn.lighten(90%), c: warn, w: 0.8pt)
  line((6.35, 3.35), (8.15, 3.35), stroke: 0.85pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.65))
  content((7.25, 3.56), anchor: "center", tiny(text(fill: warn)[`tRCD`]))
  unit(draw, (8.15, 3.08), (9.05, 3.62), tiny[`RD`], bg: warn.lighten(90%), c: warn, w: 0.8pt)
  line((9.05, 3.35), (10.85, 3.35), stroke: 0.85pt + warn, mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.65))
  content((9.95, 3.56), anchor: "center", tiny(text(fill: warn)[`tCL`]))
  unit(draw, (10.85, 3.08), (12.35, 3.62), tiny[*数据突发*], bg: warn.lighten(84%), c: warn, w: 0.8pt)
  content((13.18, 3.35), anchor: "center", tiny[须满 `tRAS`])

  // 下半部：三大主流 DRAM 代际标准形态对照
  rect((0, 0.15), (W, 2.52), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((W / 2, 2.20), anchor: "center", text(fill: accent)[*主流 DRAM 标准家族在带宽、延迟、容量与单位比特传输能耗之间的三维取舍*])

  unit(draw, (0.25, 0.35), (4.58, 1.92),
    tiny[*通用模块标准 DDR5*\ 单条拆为双 `32` 位独立子通道\ 突发长度翻倍至 `BL16`（`64 B`）\ 引入片上纠错码提升高密度良率],
    bg: white, c: ink, w: 0.78pt)

  unit(draw, (4.83, 0.35), (9.17, 1.92),
    tiny[*低功耗移动标准 LPDDR5X*\ 焊装板载短走线与低电压摆幅\ 精细时钟门控与深度睡眠模式\ 面向端侧设备与高能效轻量主机],
    bg: white, c: accent, w: 0.78pt)

  unit(draw, (9.42, 0.35), (13.75, 1.92),
    tiny[*三维堆叠标准 HBM3*\ 多层裸片硅穿孔堆叠配硅中介层\ 单堆栈 `1024` 位超宽接口低频运行\ 支撑智能加速器太字节级高带宽],
    new: true, w: 0.85pt)
})
