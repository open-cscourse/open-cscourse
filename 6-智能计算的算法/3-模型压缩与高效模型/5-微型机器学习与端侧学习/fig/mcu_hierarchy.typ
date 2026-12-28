// 三级平台存储量级对比、微控制器非对称存储与 MCUNet 算法系统协同闭环。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏：三级硬件平台与非对称存储
  rect((0.15, 0.15), (6.80, 5.65), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(35%))
  content((3.48, 5.32), [*跨平台存储鸿沟与微控制器非对称边界*])

  unit(draw, (0.35, 4.12), (6.60, 4.96),
    tiny[*云端服务器 GPU* \ 数十至上百 GB 高带宽显存，功耗数百瓦])
  unit(draw, (0.35, 3.16), (6.60, 4.00),
    tiny[*移动终端 SoC* \ 4 至 12 GB 片外 LPDDR 内存，带操作系统])

  rect((0.35, 0.35), (6.60, 2.98), radius: 0.10, fill: white, stroke: 0.9pt + accent)
  content((3.48, 2.68), small[*物联网微控制器 MCU（毫瓦级无 DRAM）*])

  unit(draw, (0.52, 0.55), (3.36, 2.32),
    tiny[*只读闪存 Flash* \ 容量 1 至 2 MB \ 存放编译机器码 \ 与 INT8 静态权重],
    bg: accent.lighten(91%), c: accent)
  unit(draw, (3.58, 0.55), (6.42, 2.32),
    tiny[*片上读写 SRAM* \ 仅 64 至 512 KB \ 存放运行调用栈与 \ 动态读写激活缓冲],
    bg: warn.lighten(92%), c: warn)

  // 右栏：MCUNet 协同设计闭环
  rect((7.20, 0.15), (13.85, 5.65), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(35%))
  content((10.52, 5.32), [*MCUNet 算法与推理引擎联合协同设计*])

  unit(draw, (7.40, 3.92), (13.65, 4.96),
    tiny[*传统分离部署瓶颈*，通用解释器挤占宝贵片上内存 \
         孤立压缩骨干网络难以兼顾任务精度与峰值激活],
    bg: warn.lighten(93%), c: warn)

  unit(draw, (7.40, 1.74), (10.26, 3.62),
    tiny[*TinyNAS 架构搜索* \ 按目标芯片定搜索空间 \ 训练权重共享超网 \ 进化筛选紧凑子网],
    new: true)
  unit(draw, (10.78, 1.74), (13.65, 3.62),
    tiny[*TinyEngine 推理引擎* \ 编译期剥离解释器 \ 按生存期静态装箱 \ 原地深度卷积削峰],
    new: true)

  line((10.29, 2.90), (10.75, 2.90), stroke: 0.85pt + accent, mark: arrow(accent))
  line((10.75, 2.45), (10.29, 2.45), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (7.40, 0.35), (13.65, 1.40),
    tiny[*联合协同收益*，省下的片上内存反哺更高输入分辨率 \
         拓宽有效特征通道容量，显著抬升端侧任务精度上限],
    bg: okcol.lighten(90%), c: okcol)

  line((8.83, 1.74), (8.83, 1.42), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((12.21, 1.74), (12.21, 1.42), stroke: 0.8pt + okcol, mark: arrow(okcol))
})
