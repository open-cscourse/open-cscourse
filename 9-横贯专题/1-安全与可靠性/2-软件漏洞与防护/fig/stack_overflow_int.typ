// 9.1.2 调用栈帧内存排布、栈缓冲区溢出代码注入与同源内存破坏变体机理图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.96

  // 左侧外框背景与标题
  rect((0, 0.08), (7.36, 6.42), radius: 0.12, fill: grey.lighten(55%), stroke: 0.7pt + ink.lighten(40%))
  content((3.68, 6.12), anchor: "center", [*调用栈帧排布与线性越界代码注入*])

  // 栈增长方向竖箭
  line((0.36, 5.42), (0.36, 1.54), stroke: 0.85pt + ink, mark: arrow(ink))
  content((0.36, 5.64), anchor: "center", tiny[高地址])
  content((0.36, 1.32), anchor: "center", tiny[低地址])

  // 正常栈帧列 (x: 0.74 .. 3.64, w = 2.90 cm)
  content((2.19, 5.68), anchor: "center", tiny(text(fill: accent)[*正常函数栈帧*]))
  unit(draw, (0.74, 4.68), (3.64, 5.44),
    [#tiny[*返回地址 `saved RIP`*]\ #tiny[`0x4012a8`（8 字节）]],
    new: true)
  unit(draw, (0.74, 3.84), (3.64, 4.60),
    [#tiny[*旧帧基址 `saved RBP`*]\ #tiny[调用者帧指针（8 字节）]],
    bg: white)
  unit(draw, (0.74, 2.22), (3.64, 3.76),
    [#tiny[*局部数组 `buf[64]`*]\ #tiny[`buf[63]` 高偏移端]\ #tiny[向上递增连续存放]\ #tiny[`buf[0]` 低偏移起点]],
    bg: safe.lighten(92%), c: safe)
  unit(draw, (0.74, 1.38), (3.64, 2.14),
    [#tiny[*当前栈顶 `RSP`*]\ #tiny[`sub rsp` 向低地址扩展]],
    bg: white)

  // 中间越界上溢方向红箭
  line((3.85, 2.32), (3.85, 5.18), stroke: 1.05pt + warn, mark: arrow(warn))

  // 越界劫持后栈帧列 (x: 4.06 .. 6.96, w = 2.90 cm)
  content((5.51, 5.68), anchor: "center", tiny(text(fill: warn)[*越界写入后栈帧*]))
  unit(draw, (4.06, 4.68), (6.96, 5.44),
    [#tiny(text(fill: warn)[*覆写为 `&buf[0]`*])\ #tiny[篡改 `ret` 弹出目标]],
    bg: warn.lighten(88%), c: warn, w: 0.95pt)
  unit(draw, (4.06, 3.84), (6.96, 4.60),
    [#tiny[*被填充字节覆盖*]\ #tiny[`0x4141414141414141`]],
    bg: warn.lighten(93%), c: warn)
  unit(draw, (4.06, 2.22), (6.96, 3.76),
    [#tiny(text(fill: warn)[*注入机器码载荷*])\ #tiny[攻击者指令序列]\ #tiny[顺高地址越过 `buf[63]`]\ #tiny[连续向上覆盖控制区]],
    bg: warn.lighten(90%), c: warn)
  unit(draw, (4.06, 1.38), (6.96, 2.14),
    [#tiny[*函数末尾执行 `ret`*]\ #tiny[弹出伪造地址至 `RIP`]],
    bg: gold.lighten(90%), c: gold)

  // 右侧回跳取指折线箭头
  line((6.96, 5.06), (7.22, 5.06), (7.22, 2.99), (6.98, 2.99), stroke: 0.95pt + warn, mark: arrow(warn))

  // 左侧底部小结
  unit(draw, (0.20, 0.24), (7.18, 1.12),
    tiny[栈帧向低地址生长而数组写入向高地址推进，漏检长度的拷贝\ 越过局部缓冲区直达栈帧顶部控制元数据],
    bg: white, c: ink.lighten(25%), w: 0.7pt)

  // 右侧同源内存破坏家族三类变体
  rect((7.56, 0.08), (W, 6.42), radius: 0.12, fill: grey.lighten(55%), stroke: 0.7pt + ink.lighten(40%))
  content((10.76, 6.12), anchor: "center", [*同源内存破坏漏洞家族三类高频变体*])

  unit(draw, (7.72, 4.44), (13.80, 5.82),
    [#small(text(fill: warn)[*1. 整数隐式转换与乘法回绕绕过检查*])\
     #tiny[负数 `-16` 过 `len <= 64`，转无符号后变巨量正数]\
     #tiny[32 位乘法 `count * 16` 回绕成小块却按原条目写入]],
    bg: warn.lighten(93%), c: warn)

  unit(draw, (7.72, 2.86), (13.80, 4.24),
    [#small(text(fill: accent)[*2. 堆缓冲区溢出与释放后重用（UAF）*])\
     #tiny[释放后留悬垂指针，分配器将槽位复用作可控数据]\
     #tiny[原指针调虚函数时解引用伪造虚表 `vptr` 劫持流]],
    new: true)

  unit(draw, (7.72, 1.28), (13.80, 2.66),
    [#small(text(fill: gold.darken(15%))[*3. 格式化字符串控制与数据混同*])\
     #tiny[`printf(buf)` 把输入当格式模板，连续 `%p` 泄露栈值]\
     #tiny[注入 `%n` 向栈上攻击者指定地址写入已输出字符总数]],
    bg: gold.lighten(92%), c: gold.darken(10%))

  unit(draw, (7.72, 0.24), (13.80, 1.10),
    [#tiny[共性根源在于线性地址空间将数据数组与控制指针]\
     #tiny[混置在同一可写区域且默认不做运行时边界校验]],
    bg: white, c: ink.lighten(25%), w: 0.7pt)
})
