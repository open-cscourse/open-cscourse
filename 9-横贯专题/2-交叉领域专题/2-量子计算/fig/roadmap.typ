// 9.2.2 全节四部分跨层重写逻辑导图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部横幅 总纲
  unit(draw, (0.0, 5.25), (14.0, 6.45), bg: accent.lighten(92%), c: accent,
    [#small[*底层物理器件与计算模型整体替换为量子叠加与纠缠态后，自底向上的全栈重写脉络*]\
     #tiny[呼应 9.2 跨层设计视角，关联 3.1.1 逻辑门、7.2.2 自动微分、7.3 编译映射、9.1.4 后量子密码与 9.1.8 纠错码]])

  // 四个核心主题卡片（宽 3.25 cm，间隔 0.33 cm，总宽 14.0 cm）
  // 卡片 1
  unit(draw, (0.0, 1.55), (3.25, 4.75), new: true,
    [#small[*1. 量子比特与量子门*]\
     #v(2pt)
     #tiny[布洛赫球面单比特叠加\
     $2^n$ 维张量积与贝尔纠缠\
     不可克隆定理约束\
     可逆酉矩阵门与完备集\
     玻恩测量坍缩与振幅干涉]])

  // 卡片 2
  unit(draw, (3.58, 1.55), (6.83, 4.75), bg: purple.lighten(93%), c: purple,
    [#small[*2. 量子线路与量子硬件*]\
     #v(2pt)
     #tiny[Grover $O(sqrt(N))$ 振幅放大\
     Shor 周期查找与密码冲击\
     超导、离子阱与中性原子\
     受限拓扑 `SWAP` 路由编译\
     $T_1, T_2$ 退相干与表面码纠错]])

  // 卡片 3
  unit(draw, (7.16, 1.55), (10.41, 4.75), bg: ok.lighten(92%), c: ok,
    [#small[*3. 量子机器学习基础*]\
     #v(2pt)
     #tiny[NISQ 经典-量子混合闭环\
     角度编码与振幅加载瓶颈\
     硬件高效变分纠缠拟设\
     泡利可观测量散粒采样\
     $plus.minus pi / 2$ 参数移位精确求导]])

  // 卡片 4
  unit(draw, (10.75, 1.55), (14.0, 4.75), bg: warn.lighten(93%), c: warn,
    [#small[*4. 噪声下的量子机器学习*]\
     #v(2pt)
     #tiny[贫瘠高原梯度方差 $O(2^(-n))$\
     局部损失与浅层初始化对策\
     密度矩阵与退极化噪声信道\
     门折叠零噪声外推（ZNE）\
     采样方差指数增长物理边界]])

  // 横向推进箭头
  line((3.27, 3.15), (3.56, 3.15), stroke: 1.0pt + ink, mark: arr(ink))
  line((6.85, 3.15), (7.14, 3.15), stroke: 1.0pt + ink, mark: arr(ink))
  line((10.43, 3.15), (10.73, 3.15), stroke: 1.0pt + ink, mark: arr(ink))

  // 顶到底连接箭头
  line((1.62, 5.23), (1.62, 4.77), stroke: 0.8pt + accent, mark: arr(accent))
  line((5.20, 5.23), (5.20, 4.77), stroke: 0.8pt + purple, mark: arr(purple))
  line((8.78, 5.23), (8.78, 4.77), stroke: 0.8pt + ok, mark: arr(ok))
  line((12.37, 5.23), (12.37, 4.77), stroke: 0.8pt + warn, mark: arr(warn))

  // 底部跨章知识锚点带
  unit(draw, (0.0, 0.0), (6.83, 1.15), bg: lightbg, c: ink.lighten(35%),
    [#tiny[*计算模型与系统编译层对标*\
     3.1.1 NAND 经典完备性 $arrow.l.r$ 单比特旋转加 `CNOT` 酉门完备集\
     7.3 图改写与寄存器分配 $arrow.l.r$ 受限耦合图布局与 `SWAP` 路由]])

  unit(draw, (7.16, 0.0), (14.0, 1.15), bg: lightbg, c: ink.lighten(35%),
    [#tiny[*安全密码、纠错容错与机器学习层对标*\
     9.1.4 对称密钥加倍与格密码迁移 $arrow.l.r$ Grover / Shor 加速边界\
     7.2.2 反向传播自动微分 $arrow.l.r$ 不可坍缩中间态下的参数移位法则]])
})
