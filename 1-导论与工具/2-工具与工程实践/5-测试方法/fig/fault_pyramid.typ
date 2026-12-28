// 缺陷传播因果链（Fault-Error-Failure）与测试金字塔经济学权衡图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 上半部：Fault -> Error -> Failure 与 RIPR 条件链
  rect((0, 4.10), (W, 6.45), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((W / 2, 6.12), anchor: "center", [*从静态缺陷到外部可观测失效的四步激活链（RIPR 模型）*])

  unit(draw, (0.25, 4.52), (3.25, 5.75),
    tiny[*静态缺陷（Fault）*\ 潜伏于源码或电路中\ 如旁路条件写错一位],
    bg: white, c: ink, w: 0.8pt)

  unit(draw, (4.40, 4.52), (7.50, 5.75),
    tiny[*内部错误（Error）*\ 运行期寄存器或内存\ 偏离预期正确状态],
    new: true, w: 0.82pt)

  unit(draw, (8.55, 5.20), (11.35, 5.88),
    tiny[*错误被掩盖（Masked）*\ 未影响最终可见输出],
    bg: grey.lighten(25%), c: ink.lighten(40%), w: 0.72pt)

  unit(draw, (8.55, 4.26), (11.35, 5.04),
    tiny[*外部失效（Failure）*\ 返回值或架构轨迹异常],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  unit(draw, (11.95, 4.26), (13.95, 5.88),
    tiny[*测试预言*\ *（Oracle）*\ 自动比对断言\ 捕获失效告警],
    new: true, w: 0.82pt)

  line((3.28, 5.14), (4.37, 5.14), stroke: 0.82pt + accent, mark: arrow(accent))
  content((3.82, 5.54), anchor: "center", tiny(text(fill: accent)[可达感染]))

  line((7.53, 5.38), (8.52, 5.54), stroke: (paint: ink.lighten(40%), thickness: 0.75pt, dash: "dashed"), mark: arrow(ink.lighten(40%)))
  line((7.53, 4.92), (8.52, 4.65), stroke: 0.85pt + warn, mark: arrow(warn))
  content((8.03, 4.40), anchor: "center", tiny(text(fill: warn)[传播]))

  line((11.38, 4.65), (11.92, 4.85), stroke: 0.85pt + warn, mark: arrow(warn))

  // 下半部：左栏测试金字塔，右栏软硬件缺陷成本阶梯
  rect((0, 0.15), (7.15, 3.85), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.58, 3.54), anchor: "center", text(fill: accent)[*测试金字塔的粒度、占比与反馈速度*])

  unit(draw, (1.72, 2.48), (5.44, 3.24),
    tiny[*端到端系统测试（约 10%）*\ 全栈真实环境，秒至分钟级],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  unit(draw, (1.02, 1.56), (6.14, 2.34),
    tiny[*集成与接口测试（约 20%）*\ 验证跨模块契约与通信，毫秒级],
    bg: white, c: accent, w: 0.8pt)

  unit(draw, (0.32, 0.62), (6.84, 1.42),
    tiny[*单元测试（约 70% 基座）*\ 隔离单函数或单模块，微秒级极速定位],
    new: true, w: 0.85pt)

  content((3.58, 0.34), anchor: "center", tiny[越往下执行越快、定位半径越小、非确定性越低])

  // 右栏：缺陷逃逸阶段与修复代价跃升
  rect((7.45, 0.15), (W, 3.85), radius: 0.12, stroke: 0.85pt + ink, fill: white)
  content((10.82, 3.54), anchor: "center", [*缺陷发现阶段后移带来的修复成本放大*])

  unit(draw, (7.70, 2.48), (13.94, 3.24),
    tiny[*编码与提交前单元测试阶段*\ 开发者本地秒级反馈，当场修改仅需数分钟],
    bg: okcol.lighten(92%), c: okcol, w: 0.78pt)

  unit(draw, (7.70, 1.56), (13.94, 2.34),
    tiny[*持续集成与系统联调阶段*\ 需跨团队排查接口与环境耦合，耗时数小时至数天],
    bg: white, c: accent, w: 0.78pt)

  unit(draw, (7.70, 0.62), (13.94, 1.42),
    tiny[*线上生产事故或芯片流片（Tape-out）后*\ 引发服务中断，芯片重新掩膜流片耗资数百万美元],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((10.82, 2.46), (10.82, 2.36), stroke: 0.8pt + ink, mark: arrow(ink))
  line((10.82, 1.54), (10.82, 1.44), stroke: 0.8pt + warn, mark: arrow(warn))
  content((10.82, 0.34), anchor: "center", tiny[回归测试网负责将缺陷拦截在最上层低成本阶段])
})
