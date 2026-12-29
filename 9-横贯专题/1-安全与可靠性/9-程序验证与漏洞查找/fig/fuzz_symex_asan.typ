// 9.1.9 覆盖率引导灰盒模糊测试、混合符号执行与 ASan 影子内存协同流水线
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.95

  // 左半部上方 灰盒模糊测试高速进化环
  unit(draw, (0, 4.30), (2.75, 6.04),
    align(center)[*种子语料库*\
      #v(2pt)
      #tiny[保存触发过新边的\ 精简高价值输入集\ 按能量调度挑种子]],
    new: true, w: 0.85pt)

  line((2.75, 5.17), (3.32, 5.17), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (3.35, 4.30), (6.05, 6.04),
    align(center)[*字节变异引擎*\
      #v(2pt)
      #tiny[位翻转、算术加减\ 边界整数替换拼接\ 每秒生成数千输入]],
    new: true, w: 0.85pt)

  line((6.05, 5.17), (6.65, 5.17), stroke: 0.85pt + ink, mark: arrow(ink))

  // 中部核心 插桩加消毒的目标二进制程序
  unit(draw, (6.68, 3.35), (9.95, 6.04),
    align(center)[*插桩目标程序*\
      #v(2pt)
      #tiny[编译期注入两类探针 \ 1. 基本块跳转边计数 \ `bitmap[prev^cur]++` \ 2. ASan / UBSan 访存\ 与算术溢出检查桩]],
    bg: gold.lighten(91%), c: gold, w: 0.9pt)

  // 边覆盖率位图反馈晋升回路
  unit(draw, (3.35, 2.48), (6.05, 3.96),
    align(center)[*边覆盖率位图*\
      #v(2pt)
      #tiny[64 KiB 共享内存表 \ 发现新控制流边即\ 将输入晋升入语料库]],
    bg: ok.lighten(92%), c: ok, w: 0.85pt)

  line((8.31, 3.35), (8.31, 3.22), (6.08, 3.22), stroke: 0.85pt + ok, mark: arrow(ok))
  line((3.35, 3.22), (1.37, 3.22), (1.37, 4.27), stroke: 0.85pt + ok, mark: arrow(ok))
  content((2.35, 3.47), anchor: "center", tiny(text(fill: ok)[新边晋升]))

  // 左半部下方 混合符号执行破魔数回路
  unit(draw, (0, 0.12), (6.05, 2.18),
    align(center)[*混合符号执行引擎（KLEE / SAGE 协同）*\
      #v(2pt)
      #tiny[当模糊测试卡在魔数校验 `x == 0xDEADBEEF`\ 收集前缀路径约束 $Phi$ 并翻转当前分支条件\ 求解 $Phi and (x = "0xDEADBEEF")$ 一步算出\ 精确破关输入样本并回注种子语料库]],
    bg: accent.lighten(93%), c: accent, w: 0.85pt)

  line((6.68, 3.90), (6.32, 3.90), (6.32, 1.15), (6.08, 1.15),
    stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"), mark: arrow(accent))
  line((1.37, 2.18), (1.37, 3.18), stroke: (paint: accent, thickness: 0.85pt), mark: arrow(accent))
  content((1.50, 2.68), anchor: "west", tiny(text(fill: accent)[精确新种子]))

  // 右列 ASan 红区与 1/8 影子内存实时故障放大器
  line((9.95, 4.70), (10.45, 4.70), stroke: 0.85pt + warn, mark: arrow(warn))

  unit(draw, (10.48, 2.48), (W, 6.04),
    align(center)[#text(fill: warn)[*ASan 影子内存放大器*]\
      #v(2pt)
      #tiny[堆块两侧包围中毒红区\ `free` 后押入隔离区防重用\ 每 8 字节映射 1 影子字节\ `(addr >> 3) + Offset`\ `0` 全合法，`1..7` 部分合法\ 负值标记越界红区或已释放\ 1 字节静默越界当场拦截]],
    bg: warn.lighten(93%), c: warn, w: 0.9pt)

  line((12.22, 2.48), (12.22, 1.88), stroke: 0.9pt + warn, mark: arrow(warn))

  unit(draw, (10.48, 0.12), (W, 1.84),
    align(center)[#text(fill: warn)[*高保真崩溃报告*]\
      #v(2pt)
      #tiny[输出精确触发输入样本\ 越界地址与分配释放调用栈\ 消除未踩页表的漏报盲区]],
    bg: warn.lighten(88%), c: warn, w: 0.9pt)

  // 中下说明框 分工互补
  unit(draw, (6.68, 0.12), (9.95, 2.18),
    align(center)[*三器协同分工*\
      #v(2pt)
      #tiny[灰盒变异负责高吞吐广度铺开\ 符号执行负责窄分支深度破关\ 消毒器负责零静默灵敏裁决]],
    bg: grey, c: ink, w: 0.8pt)
})
