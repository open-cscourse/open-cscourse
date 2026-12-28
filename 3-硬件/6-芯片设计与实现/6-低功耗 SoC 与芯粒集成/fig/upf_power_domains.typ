// 3.6.6 UPF 多电源域物理架构、头开关管、三类边界接口单元与断电唤醒时序图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 7.62] UPF 多电压与可关断电源域边界架构
  rect((0, 0), (7.62, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.81, 6.04), anchor: "center", [*UPF 多电源域与三类边界专用单元*])

  // 可关断大核域 CPU_BIG (0.90 V)
  rect((0.24, 3.26), (4.06, 5.72), radius: 0.09, fill: warn.lighten(93%),
    stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"))
  content((2.15, 5.46), anchor: "center", tiny(text(fill: warn)[*可关断域 `CPU_BIG`（`0.90 V`）*]))

  unit(draw, (0.42, 4.44), (3.88, 5.20),
    tiny[*`HVT PMOS` 头开关菊花链*\ 切断虚拟电源轨 $V_"VDD"$ 静态漏电], bg: white, c: warn)
  unit(draw, (0.42, 3.44), (3.88, 4.28),
    tiny[*状态保持触发器 `RFF`*\ 细常开轨供气球锁存器保状态], bg: white, c: ink)

  // 可关断近阈值域 NPU_NTC (0.50 V)
  rect((0.24, 1.38), (4.06, 3.04), radius: 0.09, fill: accent.lighten(93%),
    stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"))
  content((2.15, 2.80), anchor: "center", tiny(text(fill: accent)[*可关断域 `NPU_NTC`（`0.50 V`）*]))
  unit(draw, (0.42, 1.56), (3.88, 2.54),
    tiny[头开关断电 + 近阈值乘加阵列\ 盈亏平衡空闲阈值 `2.0 ms`], bg: white, c: accent)

  // 边界接口单元列 [4.26, 5.56]
  unit(draw, (4.26, 3.70), (5.56, 4.86),
    tiny[*`ISO` + `H2L`*\ 钳位浮空\ 降压转换], bg: warm.lighten(88%), c: warm)
  unit(draw, (4.26, 1.62), (5.56, 2.78),
    tiny[*`ISO` + `L2H`*\ 钳位浮空\ 升压转换], bg: warm.lighten(88%), c: warm)

  line((3.88, 4.28), (4.26, 4.28), stroke: 0.8pt + warn, mark: arrow(warn))
  line((5.56, 4.28), (5.84, 4.28), stroke: 0.8pt + warm, mark: arrow(warm))
  line((3.88, 2.20), (4.26, 2.20), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.56, 2.20), (5.84, 2.20), stroke: 0.8pt + warm, mark: arrow(warm))

  // 常开管理域 AON_PMC (0.75 V)
  rect((5.84, 1.38), (7.40, 5.72), radius: 0.09, fill: okcol.lighten(91%), stroke: 0.85pt + okcol)
  content((6.62, 5.18), anchor: "center", align(center, tiny(text(fill: okcol)[*常开域*\ `AON_PMC`\ `0.75 V`])))
  unit(draw, (5.98, 1.66), (7.26, 4.52),
    tiny[电源管理\ 控制器\ `PMC`\ \ 发隔离与\ 保持握\ 手信号], bg: white, c: okcol)

  unit(draw, (0.24, 0.18), (7.40, 1.18),
    align(center)[#small[*隔离防浮空直通电流，电平转换对齐跨电压摆幅*]\
      #v(2pt)
      #tiny[源域可先于宿域断电时插 `ISO`；跨不同电压域插 `L2H / H2L`]],
    bg: white, c: ink)

  // 右栏 [7.88, 14.15] 安全断电唤醒握手时序与软硬件功耗协同
  rect((7.88, 0), (14.15, 6.35), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((11.01, 6.04), anchor: "center", [*安全断电唤醒时序与系统协同*])

  unit(draw, (8.12, 4.14), (13.91, 5.72),
    align(center)[#small[*硬件安全断电四步顺序（Power-Down）*]\
      #tiny[1. 停时钟并排空事务  2. 拉起 `ISO` 钳位输出\
      3. 发 `SAVE` 锁入气球锁存器  4. 关头开关断电\
      （唤醒按逆序分段闭合头开关抑制涌浪电流）]],
    bg: white, c: warn)

  line((11.01, 4.14), (11.01, 3.82), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (8.12, 2.10), (13.91, 3.80),
    align(center)[#small[*电源门控盈亏平衡时间 $T_"breakeven"$*]\
      #tiny[唤醒充电耗能 $E_"wakeup"$，空闲时长须满足\
      $T_"idle" > E_"wakeup" \/ (P_"leak,on" - P_"leak,off")$ 方获净收益\
      实测 `CPU_BIG` 需 `1.6 ms`，`NPU_NTC` 需 `2.0 ms`]],
    new: true)

  unit(draw, (8.12, 0.18), (13.91, 1.84),
    align(center)[#small[*操作系统 `P-state`（`DVFS`）与 `C-state` 协同*]\
      #tiny[升频遵循*先升压后升频*，降频遵循*先降频后降压*\
      空闲态依预计休眠时长从门控时钟递进至深度断电]],
    bg: okcol.lighten(91%), c: okcol)
})
