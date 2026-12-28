// 计算机系统与智能计算软硬件抽象沙漏栈及抽象泄漏延迟量级对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左侧：软硬件抽象沙漏与全书章节映射
  rect((0, 0.58), (9.15, 6.55), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((4.575, 6.20), anchor: "center", [*软硬件抽象沙漏栈（每一层用下层多步解释本层一步）*])

  unit(draw, (0.35, 5.02), (8.80, 5.86),
    tiny[*应用与算法层（第 2、6、8.3 章）*\ 高级语言程序、数据库查询与大模型训练推理算法],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (0.55, 3.78), (4.45, 4.86),
    tiny[*传统系统软件（第 2、4 章）*\ 编译器链接器与操作系统\ 网络协议栈与分布式共识],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (4.70, 3.78), (8.60, 4.86),
    tiny[*智能计算软件（第 7、8 章）*\ 深度学习框架与 AI 编译器\ 分块核函数与集合通信库],
    new: true, w: 0.78pt)

  // 沙漏窄腰：ISA 与设备执行契约
  unit(draw, (1.35, 2.52), (7.80, 3.60),
    tiny[*软硬件分界窄腰契约（第 2.3、5.3、7.1 节）*\ 指令集架构（ISA）与加速器执行接口\ 向上承诺语义稳定，向下释放微结构换代空间],
    bg: accent.lighten(86%), c: accent, w: 0.95pt)

  unit(draw, (0.75, 1.56), (8.40, 2.36),
    tiny[*微结构、存储与并行互连层（第 3.2 至 3.5、5、7.1 章）*\ 流水线多核、多级缓存与 DRAM、互连总线及张量核心],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (0.35, 0.72), (8.80, 1.44),
    tiny[*数字逻辑与芯片实现层（第 3.1、3.6 节，跨层见第 9 章）*\ 晶体管开关、组合与时序逻辑门、逻辑综合与先进封装芯粒],
    bg: white, c: ink, w: 0.75pt)

  // 右侧：有漏洞的抽象与延迟数量级阶梯
  let dx = 9.45
  rect((dx, 0.58), (W, 6.55), radius: 0.12, stroke: 0.85pt + warn, fill: warn.lighten(95%))
  content(((dx + W) / 2, 6.20), anchor: "center", text(fill: warn)[*抽象泄漏与访存延迟跨度*])

  let tiers = (
    (5.12, 5.86, [`0.3 ~ 1 ns`], [寄存器与一级缓存命中]),
    (4.24, 4.98, [`60 ~ 100 ns`], [主存 DRAM 随机读取]),
    (3.36, 4.10, [`20 ~ 100 us`], [固态闪存盘随机读取]),
    (2.48, 3.22, [`10 ~ 150 ms`], [跨地域广域网络往返]),
  )

  for (y0, y1, lat, desc) in tiers {
    unit(draw, (dx + 0.25, y0), (W - 0.25, y1),
      tiny[*#desc*\ 典型耗时 #lat],
      bg: white, c: ink.lighten(15%), w: 0.72pt)
  }

  unit(draw, (dx + 0.25, 0.72), (W - 0.25, 2.32),
    tiny[*穿透抽象学习底层的原因*\ 延迟横跨八个数量级\ 位宽溢出、缓存未命中与\ 缺页换入会剧烈改变性能],
    bg: warn.lighten(90%), c: warn, w: 0.8pt)

  content((W / 2, 0.18), anchor: "center",
    small[窄腰接口保障软件跨代兼容，穿透层次洞察物理瓶颈则是编写高性能高可靠系统的前提])
})
