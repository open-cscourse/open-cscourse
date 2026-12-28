// 5.2.5 反汇编内层循环三要素核验法与跨代微结构经验式自动调优闭环图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半图 x in [0, 6.64]: 反汇编内层循环核验三要素
  rect((0, 0.10), (6.64, 6.38), radius: 0.12, fill: grey.lighten(45%), stroke: 0.85pt + ink)
  content((3.32, 6.08), anchor: "center", small[*反汇编内层循环（`.L3`）三要素核验法*])

  rect((0.24, 4.54), (6.40, 5.76), radius: 0.10, fill: white, stroke: 0.75pt + ink)
  content((0.36, 5.15), anchor: "west",
    align(left)[#tiny[`.L3:` \
      ` vfmadd231pd (%rdi,%rax), %ymm8, %ymm0` \
      ` vfmadd231pd 32(%rdi,%rax), %ymm8, %ymm1` \
      ` add $64, %rax; cmp %rdx, %rax; jne .L3`]])

  unit(draw, (0.24, 3.12), (6.40, 4.34),
    align(center)[#tiny(text(fill: okcol)[*① 核查指令助记符后缀（确认向量化）*]) \
      #tiny[`pd` 与 `ps` 代表打包多元素向量运算 \ 若退化为 `sd` 或 `ss` 则仅处理单元素标量]],
    bg: okcol.lighten(92%), c: okcol, w: 0.8pt)

  unit(draw, (0.24, 1.68), (6.40, 2.90),
    align(center)[#tiny(text(fill: accent)[*② 核查目的寄存器环（确认指令级并行）*]) \
      #tiny[`%ymm0` 至 `%ymm7` 互不相同代表八链并发 \ 若反复读写同一 `%xmm0` 则卡在串行延迟界]],
    bg: accent.lighten(92%), c: accent, w: 0.8pt)

  unit(draw, (0.24, 0.24), (6.40, 1.46),
    align(center)[#tiny(text(fill: warn)[*③ 核查栈指针访存（排查寄存器溢出）*]) \
      #tiny[循环体内若出现 `vmovapd %ymm, 32(%rsp)` \ 说明展开过度耗尽寄存器引发栈帧溢出回写]],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  // 右半图 x in [7.00, 14.00]: 经验式自动调优闭环（ATLAS / FFTW 范式）
  rect((7.00, 0.10), (14.00, 6.38), radius: 0.12, fill: purple.lighten(95%), stroke: 0.85pt + purple)
  content((10.50, 6.08), anchor: "center", small(text(fill: purple)[*经验式自动调优闭环（ATLAS 与 FFTW 范式）*]))

  unit(draw, (7.24, 4.56), (10.22, 5.70),
    tiny[*参数化代码生成器* \ 枚举向量宽 $W$ 与展开 $u$ \ 累加路数 $k$ 与分块 $b$],
    bg: white, c: purple, w: 0.8pt)

  unit(draw, (10.78, 4.56), (13.76, 5.70),
    tiny[*目标机器编译与计时* \ 原生编译器生成候选微核 \ 周期计数器实测稳态 `CPE`],
    bg: white, c: purple, w: 0.8pt)

  unit(draw, (7.64, 2.98), (13.36, 4.10),
    tiny[*搜索引擎反馈寻优（网格 / 进化 / 代价模型）* \ 淘汰触发寄存器溢出或流水线停顿的次优变体],
    bg: purple.lighten(86%), c: purple, w: 0.85pt)

  line((10.22, 5.13), (10.78, 5.13), stroke: 0.85pt + purple, mark: arrow(purple))
  line((12.26, 4.56), (11.60, 4.10), stroke: 0.85pt + purple, mark: arrow(purple))
  line((9.40, 4.10), (8.74, 4.56), stroke: 0.85pt + purple, mark: arrow(purple))

  // 底部跨代际微结构自适应对照
  unit(draw, (7.24, 0.28), (10.38, 2.58),
    align(center)[#small(text(fill: accent)[*一代核（16 寄存器）*]) \ #v(2pt)
      #tiny[$W_"max" = 4$，延迟 $L = 4$ \ 可用累加寄存器 $10$ 个 \ 自动选定 $W=4, k=8$ \ 达 `48.0 G/s` 避开溢出]],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (10.62, 0.28), (13.76, 2.58),
    align(center)[#small(text(fill: okcol)[*二代核（32 寄存器）*]) \ #v(2pt)
      #tiny[$W_"max" = 8$，深流水 $L = 5$ \ 可用累加寄存器 $24$ 个 \ 自动升至 $W=8, k=10$ \ 达 `96.0 G/s` 满吞吐]],
    bg: white, c: okcol, w: 0.8pt)
})
