// 9.1.6 微结构时序侧信道的三层纵深防御体系与性能代价权衡图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.00

  // 顶层 密码软件与算法层
  rect((0, 4.54), (W, 6.60), radius: 0.12, fill: ok.lighten(93%), stroke: 0.85pt + ok)
  content((W / 2, 6.32), anchor: "center",
    small(text(fill: ok)[*第一层 密码软件层常数时间编程规范（消除秘密相关的控制流、访存地址与指令周期差）*]))

  unit(draw, (0.24, 4.72), (4.52, 6.02),
    tiny[*禁秘密条件分支*\ 全字位掩码 `-(b & 1)` 恒定选择\ 全长异或累积替代短路字节比对], bg: white, c: ok)
  unit(draw, (4.86, 4.72), (9.14, 6.02),
    tiny[*禁秘密数组查表*\ 淘汰软件 AES `T-table` 查表\ 改用寄存器位切片或硬件 `AES-NI`], bg: white, c: ok)
  unit(draw, (9.48, 4.72), (13.76, 6.02),
    tiny[*禁秘密入变长周期指令*\ 避开周期随数值变化的除法 `DIV`\ 审查汇编严防掩码被优化回跳转], bg: white, c: ok)

  line((W / 2, 4.54), (W / 2, 4.20), stroke: 0.85pt + ink, mark: arrow(ink))

  // 中层 编译器与操作系统层
  rect((0, 2.22), (W, 4.18), radius: 0.12, fill: accent.lighten(93%), stroke: 0.85pt + accent)
  content((W / 2, 3.90), anchor: "center",
    small(text(fill: accent)[*第二层 编译器与操作系统层隔离缓解（阻断跨域地址映射、误推测越界与共享页去重）*]))

  unit(draw, (0.24, 2.40), (4.52, 3.62),
    tiny[*内核页表隔离 KPTI*\ 用户态页表剥离内核数据页映射\ 阻断 Meltdown，增系统调用开销], bg: white, c: accent)
  unit(draw, (4.86, 2.40), (9.14, 3.62),
    tiny[*抗 Spectre 编译插桩*\ 无分支数组下标掩码裁剪越界值\ `Retpoline` 与 `IBRS` 隔离间接跳转], bg: white, c: accent)
  unit(draw, (9.48, 2.40), (13.76, 3.62),
    tiny[*运行时域隔离策略*\ 浏览器按站点拆进程并降计时精度\ 云宿主机禁跨租户 KSM 与超线程], bg: white, c: accent)

  line((W / 2, 2.22), (W / 2, 1.88), stroke: 0.85pt + ink, mark: arrow(ink))

  // 底层 处理器微结构硬件层
  rect((0, 0.08), (W, 1.86), radius: 0.12, fill: gold.lighten(93%), stroke: 0.85pt + gold)
  content((W / 2, 1.58), anchor: "center",
    small(text(fill: gold)[*第三层 处理器微结构层空间隔离与散列随机化（从硬件资源分配上瓦解冲突探测）*]))

  unit(draw, (0.24, 0.24), (4.52, 1.32),
    tiny[*缓存路划分（Intel CAT）*\ 按安全域独占分配组相联缓存路\ 禁止低敏租户驱逐高敏域缓存行], bg: white, c: gold)
  unit(draw, (4.86, 0.24), (9.14, 1.32),
    tiny[*密码学散列缓存（CEASER）*\ 动态轮换硬件密钥加密地址映射\ 瓦解固定冲突驱逐集稳定构造], bg: white, c: gold)
  unit(draw, (9.48, 0.24), (13.76, 1.32),
    tiny[*安全推测缓冲微结构*\ 未退休推测取数暂存不可见缓冲\ 确认无异常后再写入主缓存目录], bg: white, c: gold)
})
