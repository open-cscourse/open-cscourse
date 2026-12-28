// 编译期静态端侧训练引擎（TTE）四步流水线与端侧持续学习防遗忘三条路线。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半部：编译期静态端侧训练引擎
  rect((0.15, 2.75), (13.85, 5.75), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(35%))
  content((7.00, 5.42), [*编译期静态端侧训练引擎（CPU 主机离线优化并下发裸机代码）*])

  unit(draw, (0.35, 3.02), (3.32, 5.02),
    tiny[*1. 离线展开反向图* \ 编译期建符号导数图 \ 注入 QAS 因子 $s_W^(-2)$ \ 平衡全整数梯度步长],
    new: true)
  unit(draw, (3.72, 3.02), (6.69, 5.02),
    tiny[*2. 稀疏死节点裁剪* \ 剥离截断点前反向图 \ 将激活保存算子切片 \ 至选中通道子集 $S$],
    new: true)
  unit(draw, (7.09, 3.02), (10.06, 5.02),
    tiny[*3. 重排与原地更新* \ 算出梯度立即改权重 \ 免辟持久权重梯度区 \ 当即复用激活缓冲区],
    new: true)
  unit(draw, (10.46, 3.02), (13.65, 5.02),
    tiny[*4. 静态装箱生 C 码* \ 按生存期紧凑排偏移 \ 省去运行时微分引擎 \ 输出定点 SIMD 核函数],
    bg: okcol.lighten(88%), c: okcol)

  line((3.35, 4.02), (3.69, 4.02), stroke: 0.85pt + accent, mark: arrow(accent))
  line((6.72, 4.02), (7.06, 4.02), stroke: 0.85pt + accent, mark: arrow(accent))
  line((10.09, 4.02), (10.43, 4.02), stroke: 0.85pt + okcol, mark: arrow(okcol))

  // 下半部：端侧持续学习三条防遗忘路线
  rect((0.15, 0.12), (13.85, 2.48), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(35%))
  content((7.00, 2.16), [*端侧流式分布演进下的持续学习与防灾难性遗忘路线对比*])

  unit(draw, (0.35, 0.30), (4.52, 1.84),
    tiny[*弹性权重固化正则化 EWC* \ 用费舍尔信息 $F_i$ 约束关键权重 \ 仅在稀疏可训子集存旧任务锚点],
    bg: white, c: accent)
  unit(draw, (4.91, 0.30), (9.09, 1.84),
    tiny[*冻结交界处的潜在特征回放* \ 免存数十 KB 原始高分辨率图像 \ 缓存数百字节量化深层特征重放],
    bg: white, c: warm)
  unit(draw, (9.48, 0.30), (13.65, 1.84),
    tiny[*参数隔离的轻量低秩分支* \ 共享只读 Flash 内冻结主干权重 \ 按用户或工况切换数十 KB 补丁],
    bg: white, c: okcol)
})
