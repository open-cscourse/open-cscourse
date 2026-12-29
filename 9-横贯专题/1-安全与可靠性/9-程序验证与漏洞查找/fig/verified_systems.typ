// 9.1.9 系统软件形式化验证里程碑精化链与证明工程边界
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  // 上半部 端到端正向精化与可信编译链
  content((W / 2, 6.32), anchor: "center",
    small[*系统软件从高层抽象规约到硬件机器码的端到端精化与语义保持证明链*])

  let bw = 3.03
  let gap = 0.66
  let stages = (
    (0 * (bw + gap), [*高层抽象规约*],
      [Isabelle / Coq 状态机 \ 访问凭证隔离不变式 \ 磁盘断电崩溃状态集], accent),
    (1 * (bw + gap), [*可执行设计规约*],
      [确定性内核算法模型 \ 消除非确定性调度歧义 \ 衔接低层数据结构布局], accent),
    (2 * (bw + gap), [*系统实现源码*],
      [seL4 约 1 万行 C 代码 \ FSCQ 崩溃安全日志层 \ EverCrypt 常数时间源码], ok),
    (3 * (bw + gap), [*目标机器指令*],
      [ARM / x86 二进制码 \ 经 CompCert 可信编译 \ 或二进制翻译等价校验], gold),
  )

  for (x, title, desc, col) in stages {
    unit(draw, (x, 4.10), (x + bw, 5.96),
      align(center)[#text(fill: col)[#title] \ #v(3pt) #tiny(desc)],
      bg: col.lighten(92%), c: col, w: 0.85pt)
  }

  let rlabels = ([一阶\ 精化], [源码\ 精化], [可信\ 编译])
  for i in range(3) {
    let xf = (i + 1) * bw + i * gap
    let xt = (i + 1) * (bw + gap)
    line((xf + 0.04, 4.95), (xt - 0.04, 4.95), stroke: 0.85pt + ink, mark: arrow(ink))
    content(((xf + xt) / 2, 5.42), anchor: "center", align(center, tiny(rlabels.at(i))))
  }

  // 中部 四大系统验证里程碑卡片
  let cw = 3.30
  let cgap = 0.30
  let cards = (
    (0 * (cw + cgap), [*seL4 微内核*],
      [证明功能正确与访问隔离 \ 零缓冲区溢出与空指针错 \ 约 1 万行 C 配 20 万行证明]),
    (1 * (cw + cgap), [*CompCert 编译器*],
      [消除 GCC/LLVM 错误编译 \ Coq 证明十余趟优化变换 \ 严格保持源码可观察行为]),
    (2 * (cw + cgap), [*FSCQ 崩溃安全存储*],
      [崩溃霍尔逻辑建模随时掉电 \ 覆盖块缓存异步乱序刷盘 \ 证明恢复过程绝不丢已提交块]),
    (3 * (cw + cgap), [*TLA+ 与 EverCrypt*],
      [AWS 用 TLA+ 检出分布式错 \ 密码原语证数学功能等价 \ 兼证分支访存与密钥无关]),
  )

  for (x, title, desc) in cards {
    unit(draw, (x, 1.88), (x + cw, 3.74),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(desc)],
      new: false, c: accent, w: 0.8pt)
  }

  // 下半部 定量工程成本与 TCB 分层投入边界
  unit(draw, (0, 0.02), (8.75, 1.66),
    align(center)[*证明工程膨胀比与演进维护成本*\
      #v(2pt)
      #tiny[交互式证明脚本量常达实现代码的 5 至 20 倍（seL4 耗时约 20 人年）\ 每次新增硬件特性或修改接口均须同步修补不变式，难以覆盖千万行应用]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)

  unit(draw, (9.05, 0.02), (W, 1.66),
    align(center)[*显式规约假设边界*\
      #v(1pt)
      #tiny[证明依托底层硬件 ISA、MMU\ 缓存时序与启动汇编假设成立\ 规约之外仍需侧信道与物理防护]],
    bg: grey, c: ink, w: 0.85pt)
})
