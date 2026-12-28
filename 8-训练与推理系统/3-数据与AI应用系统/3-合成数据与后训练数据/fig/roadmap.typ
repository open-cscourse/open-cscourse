// 8.3.3 逻辑结构导图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部核心系统问题横幅 (x: 0.0..14.2, y: 6.50..7.80)
  unit(draw, (0.0, 6.50), (14.2, 7.80), bg: accent.lighten(90%), c: accent, [
    *核心系统问题*（突破高质量人类文本存量瓶颈与复杂推理对齐监督信号稀缺）\
    #tiny[如何依托外部可靠验证器抑制递归模型崩溃、以异构解耦架构高吞吐低成本生产合成语料，并系统雕琢三阶段后训练数据与全链路血缘]
  ])

  // 三条向下的分流箭头
  line((2.25, 6.50), (2.25, 5.98), stroke: 0.85pt + accent, mark: arrow(accent))
  line((7.10, 6.50), (7.10, 5.98), stroke: 0.85pt + amb, mark: arrow(amb))
  line((11.95, 6.50), (11.95, 5.98), stroke: 0.85pt + okc, mark: arrow(okc))

  // 第一栏 合成数据的原理与方法 (x: 0.0..4.50, y: 1.25..5.98)
  rect((0.0, 1.25), (4.50, 5.98), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((2.25, 5.62), anchor: "center", text(weight: "bold", fill: accent, [1. 合成数据的原理与方法]))

  unit(draw, (0.22, 4.08), (4.28, 5.28), bg: white, c: accent, [
    #small[*知识重写与指令演化*]\
    #tiny[教材化重构提升低质网页信息密度\ `Self/Evol-Instruct` 深广度演化]
  ])
  unit(draw, (0.22, 2.75), (4.28, 3.95), bg: white, c: accent, [
    #small[*外部验证拒绝采样与博弈*]\
    #tiny[利用验证易而生成难的非对称属性\ 多采样 `pass@k` 过滤加多角色交互]
  ])
  unit(draw, (0.22, 1.42), (4.28, 2.62), bg: warn.lighten(92%), c: warn, [
    #small[*模型崩溃机理与锚点防线*]\
    #tiny[无验证多代递归导致长尾模式灭绝\ 确定性核验配真实人类语料锚定分布]
  ])

  // 第二栏 合成数据系统 (x: 4.85..9.35, y: 1.25..5.98)
  rect((4.85, 1.25), (9.35, 5.98), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((7.10, 5.62), anchor: "center", text(weight: "bold", fill: amb, [2. 合成数据系统]))

  unit(draw, (5.07, 4.08), (9.13, 5.28), bg: white, c: amb, [
    #small[*离线高吞吐批推理加速*]\
    #tiny[共享提示词与源文档前缀键值缓存\ 超大批连续批处理推高解码计算强度]
  ])
  unit(draw, (5.07, 2.75), (9.13, 3.95), bg: white, c: amb, [
    #small[*GPU 生成与 CPU 沙箱解耦*]\
    #tiny[异步队列隔离慢速死循环不可信测试\ 千核轻量沙箱并发编译与单测核验]
  ])
  unit(draw, (5.07, 1.42), (9.13, 2.62), bg: amb.lighten(92%), c: amb, [
    #small[*双层去重与有效成本核算*]\
    #tiny[`MinHash` 与语义嵌入抑制句式同质\ 结合通过率 $p_"pass"$ 核算合格样本成本]
  ])

  // 第三栏 后训练数据工程 (x: 9.70..14.20, y: 1.25..5.98)
  rect((9.70, 1.25), (14.20, 5.98), radius: 0.12, fill: soft, stroke: 0.8pt + okc)
  content((11.95, 5.62), anchor: "center", text(weight: "bold", fill: okc, [3. 后训练数据工程]))

  unit(draw, (9.92, 4.08), (13.98, 5.28), bg: white, c: okc, [
    #small[*SFT 有监督微调指令集*]\
    #tiny[`LIMA` 启示下兼顾复杂度与覆盖度\ 多轮对话格式规范与工具轨迹清洗]
  ])
  unit(draw, (9.92, 2.75), (13.98, 3.95), bg: white, c: okc, [
    #small[*人类与 AI 偏好对齐数据*]\
    #tiny[成对样本一致性 `Kappa` 与宪法准则\ 长度分层配平与反阿谀奉承去偏控制]
  ])
  unit(draw, (9.92, 1.42), (13.98, 2.62), bg: okc.lighten(92%), c: okc, [
    #small[*RLVR 可验证题库工程*]\
    #tiny[剔除可猜中题与篡改单测奖励黑客\ 按基座通过率筛选最近发展区题目]
  ])

  // 栏目间推进箭头
  line((4.50, 3.60), (4.85, 3.60), stroke: 0.85pt + ink, mark: arrow(ink))
  line((9.35, 3.60), (9.70, 3.60), stroke: 0.85pt + ink, mark: arrow(ink))

  // 底部汇流横幅 (x: 0.0..14.2, y: 0.0..0.96)
  line((2.25, 1.25), (2.25, 0.96), stroke: 0.75pt + accent, mark: arrow(accent))
  line((7.10, 1.25), (7.10, 0.96), stroke: 0.75pt + amb, mark: arrow(amb))
  line((11.95, 1.25), (11.95, 0.96), stroke: 0.75pt + okc, mark: arrow(okc))

  unit(draw, (0.0, 0.0), (14.2, 0.96), bg: grey, c: ink, [
    #small[*全生命周期数据血缘追踪（Data Provenance）与上下游系统闭环*]\
    #tiny[承接 8.3.2 预训练语料去重去污 | 记录源许可证、模型版本、提示哈希与沙箱日志 | 供给 8.1.9 RLVR 训练并严守 8.3.4 评测集零泄漏]
  ])
})
