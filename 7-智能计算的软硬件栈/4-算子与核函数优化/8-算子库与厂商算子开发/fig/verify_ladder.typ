// 7.4.8 自定义算子接入框架的三要素与四级工程验收流水线。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左侧 框架接入三要素 (0 .. 4.10)
  rect((0, 0.10), (4.10, 6.00), radius: 0.12, fill: grey.lighten(45%), stroke: 0.75pt + ink.lighten(35%))
  content((2.05, 5.66), anchor: "center", [*自定义算子框架接入*])

  unit(draw, (0.25, 4.08), (3.85, 5.28),
    align(center)[#text(fill: accent)[*1. 模式声明与元函数*] \
      #tiny[定义参数类型与读写属性 \ 提供零显存形状推导函数]],
    new: true)

  line((2.05, 4.08), (2.05, 3.74), stroke: 0.75pt + accent, mark: arrow(accent))

  unit(draw, (0.25, 2.22), (3.85, 3.72),
    align(center)[#text(fill: accent)[*2. 设备键多后端分派*] \
      #tiny[按输入张量设备键查表 \ 分派至 GPU 或昇腾实现 \ 保持前端模型代码不变]],
    new: true)

  line((2.05, 2.22), (2.05, 1.88), stroke: 0.75pt + accent, mark: arrow(accent))

  unit(draw, (0.25, 0.35), (3.85, 1.86),
    align(center)[#text(fill: accent)[*3. 自动微分反向绑定*] \
      #tiny[保存前向最小必需中间量 \ 注册反向梯度核函数节点 \ 衔接计算图链式求导引擎]],
    new: true)

  line((4.12, 3.05), (4.65, 3.05), stroke: 0.9pt + ink, mark: arrow(ink))

  // 右侧 四级工程验收阶梯 (4.68 .. 14.20)
  rect((4.68, 0.10), (14.20, 6.00), radius: 0.12, fill: grey.lighten(45%), stroke: 0.75pt + ink.lighten(35%))
  content((9.44, 5.66), anchor: "center", [*工业级自定义算子四级工程验收流水线*])

  let tiers = (
    (4.24, 5.30, accent, accent.lighten(90%),
      [*第一级（单算子双容差混合精度核验）*],
      [以 FP64 或 FP32 为基准，逐元素核验 $|u - v| <= "atol" + "rtol" dot |v|$ 并拦截非有限值]),
    (2.92, 3.98, accent, accent.lighten(90%),
      [*第二级（边角形状与非连续内存压力测试）*],
      [覆盖非整除素数尾块、零长度张量、跨步非连续视图、字节对齐与极值输入]),
    (1.60, 2.66, accent, accent.lighten(90%),
      [*第三级（自动微分反向梯度一致性校验）*],
      [小尺寸双精度有限差分数值梯度核验，结合大尺寸高精度解析反向与梯度累加]),
    (0.28, 1.34, ok_col, ok_col.lighten(90%),
      [*第四级（整网端到端收敛与系统性能回归）*],
      [对齐百步以上训练损失曲线，核验多轮迭代显存零泄漏、多流并发与图捕获]),
  )

  for i in range(4) {
    let (y1, y2, col, bg_c, title, desc) = tiers.at(i)
    unit(draw, (4.92, y1), (13.98, y2),
      align(center)[#text(fill: col)[#title] \ #tiny(desc)],
      bg: bg_c, c: col, w: 0.85pt)
    if i < 3 {
      let y_next_top = tiers.at(i + 1).at(1)
      line((9.45, y1), (9.45, y_next_top + 0.02), stroke: 0.8pt + ink, mark: arrow(ink))
    }
  }
})
