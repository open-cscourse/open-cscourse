// 1.2.6 逐条取指译码解释器与动态二进制翻译及块链接对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 分隔虚线
  line((6.82, 0.20), (6.82, 5.75), stroke: (paint: grey.darken(25%), thickness: 0.9pt, dash: "dashed"))

  // 左半栏标题
  content((3.30, 5.60), anchor: "center", small(text(fill: ink)[*一、逐条解释型功能模拟器（RARS / Spike）*]))

  unit(draw, (0.15, 4.30), (6.45, 5.22),
    align(center)[*目标机架构状态容器*\
      #tiny[`PC` 程序计数器、`x0..x31` 寄存器堆、`4 KiB` 稀疏分页内存字典]],
    bg: grey.lighten(35%), c: ink, w: 0.8pt)

  unit(draw, (0.15, 2.75), (2.00, 3.72),
    align(center)[*取指*\ #tiny[按 `PC` 读字\ 判压缩指令]],
    new: true, w: 0.85pt)

  unit(draw, (2.30, 2.75), (4.20, 3.72),
    align(center)[*位域译码*\ #tiny[移位掩码提取\ 符号扩展立即数]],
    new: true, w: 0.85pt)

  unit(draw, (4.50, 2.75), (6.45, 3.72),
    align(center)[*分派执行*\ #tiny[跳表间接分支\ 写回目标状态]],
    new: true, w: 0.85pt)

  line((2.00, 3.23), (2.30, 3.23), stroke: 0.8pt + accent, mark: arrow(accent))
  line((4.20, 3.23), (4.50, 3.23), stroke: 0.8pt + accent, mark: arrow(accent))
  line((1.07, 4.30), (1.07, 3.72), stroke: 0.8pt + ink, mark: arrow(ink))
  line((5.47, 3.72), (5.47, 4.30), stroke: 0.8pt + ink, mark: arrow(ink))

  // 循环回边提示瓶颈
  line((5.47, 2.75), (5.47, 2.15), (1.07, 2.15), (1.07, 2.75), stroke: 0.8pt + warn, mark: arrow(warn))
  content((3.27, 1.90), anchor: "center", tiny(text(fill: warn)[热点循环每条指令均重复取指、掩码译码与间接分支]))

  unit(draw, (0.15, 0.28), (6.45, 1.48),
    align(center)[*系统调用 `ecall` 的两种承接路径*\
      #tiny[用户态代理直接读取 `a7` 与 `a0..a2` 转发宿主机操作系统服务\ 全系统陷入切换特权级并跳往 `mtvec` 或 `stvec` 交由目标内核]],
    bg: warn.lighten(94%), c: warn, w: 0.8pt)

  // 右半栏标题
  content((10.50, 5.60), anchor: "center", small(text(fill: accent)[*二、动态二进制翻译与全系统支撑（QEMU TCG）*]))

  unit(draw, (7.10, 4.30), (10.22, 5.22),
    align(center)[*目标基本块 `TB`*\ #tiny[单入口连续扫描\ 直至分支跳转指令]],
    bg: grey.lighten(35%), c: ink, w: 0.8pt)

  unit(draw, (10.68, 4.30), (13.90, 5.22),
    align(center)[*微操作 `TCG IR`*\ #tiny[前端平台无关提升\ 常量折叠后端生成]],
    new: true, w: 0.85pt)

  line((10.22, 4.76), (10.68, 4.76), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.29, 4.30), (12.29, 3.82), stroke: 0.85pt + accent, mark: arrow(accent))

  // 翻译代码缓存大框
  rect((7.10, 1.75), (13.90, 3.82), radius: 0.12, fill: accent.lighten(95%), stroke: 0.85pt + accent)
  content((10.50, 3.55), anchor: "center", tiny(text(fill: accent)[*宿主机翻译代码缓存（Code Cache）直接运行原生机器码*]))

  unit(draw, (7.32, 2.02), (9.96, 3.22),
    align(center)[*原生块 `Host_TB1`*\ #tiny[一条目标指令仅占\ 数条宿主机原生指令]],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (11.04, 2.02), (13.68, 3.22),
    align(center)[*原生块 `Host_TB2`*\ #tiny[命中后零重译码开销\ 脱离解释分派主循环]],
    bg: white, c: accent, w: 0.8pt)

  line((9.96, 2.62), (11.04, 2.62), stroke: 1.0pt + ok_c, mark: arrow(ok_c))
  content((10.50, 2.95), anchor: "center", tiny(text(fill: ok_c)[*块链接*]))
  content((10.50, 2.28), anchor: "center", tiny(text(fill: ok_c)[直接跳转]))

  unit(draw, (7.10, 0.28), (13.90, 1.48),
    align(center)[*全系统硬件虚拟化三大核心组件*\
      #tiny[虚拟 `MMU` 与软件旁路快表 `soft-TLB` 加速两级地址转换\ 外设物理区间 `MMIO` 读写回调与虚拟中断控制器定时注入]],
    bg: ok_c.lighten(93%), c: ok_c, w: 0.8pt)
})
