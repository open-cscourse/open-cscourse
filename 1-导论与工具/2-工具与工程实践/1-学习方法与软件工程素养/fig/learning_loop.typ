// 1.2.1 系统课程四步科学求证闭环与盲目试错误区对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 反面误区 (0 .. 4.30)
  rect((0, 1.30), (4.30, 5.95), radius: 0.12, fill: warn.lighten(95%), stroke: 0.85pt + warn)
  content((2.15, 5.62), anchor: "center", text(fill: warn)[*低效误区（盲目试错猜谜）*])

  unit(draw, (0.25, 4.30), (4.05, 5.25),
    tiny[随机修改多处编译参数或指针\ 依赖二手碎片帖拼凑代码片段],
    bg: white, c: warn, w: 0.75pt)
  line((2.15, 4.30), (2.15, 3.88), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (0.25, 2.90), (4.05, 3.85),
    tiny[未经理解直接粘贴大模型生成\ 代码，缺乏环境与输入记录],
    bg: white, c: warn, w: 0.75pt)
  line((2.15, 2.90), (2.15, 2.48), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (0.25, 1.50), (4.05, 2.45),
    tiny[*后果* 偶然跑通却不知机理\ 换一组边界输入即崩溃失控],
    bg: warn.lighten(88%), c: warn, w: 0.8pt)

  // 右栏 科学求证闭环 (4.65 .. 14.20，宽 9.55 cm)
  rect((4.65, 1.30), (W, 5.95), radius: 0.12, fill: accent.lighten(96%), stroke: 0.85pt + accent)
  content((9.42, 5.62), anchor: "center", text(fill: accent)[*系统课程科学求证四步闭环（建立在可观测证据之上）*])

  // 四个步骤排成 2x2 环形闭环，每框宽 4.10 cm (最多 14 汉字/行)，高 1.25 cm
  // 左上 1
  unit(draw, (4.95, 4.02), (9.05, 5.25),
    [*1. 研读一手规范建立模型*\ #tiny[查阅指令手册、标准文档与源码\ 画出状态迁移与内存布局模型]],
    new: true, w: 0.85pt)
  // 右上 2
  unit(draw, (9.80, 4.02), (13.90, 5.25),
    [*2. 推导可证伪定量预测*\ #tiny[由心智模型推出特定输入下\ 的精确输出、耗时或计数器值]],
    new: true, w: 0.85pt)
  // 右下 3
  unit(draw, (9.80, 1.62), (13.90, 2.85),
    [*3. 执行最小受控实验*\ #tiny[剥离无关模块，单次只改一处\ 固定种子与环境采集真实数据]],
    new: true, w: 0.85pt)
  // 左下 4
  unit(draw, (4.95, 1.62), (9.05, 2.85),
    [*4. 比对证据修正模型*\ #tiny[吻合则归档可复现实验记录\ 偏离则定位隐藏假设更新认知]],
    bg: okcol.lighten(90%), c: okcol, w: 0.85pt)

  // 四条闭环箭头
  line((9.08, 4.64), (9.77, 4.64), stroke: 0.85pt + accent, mark: arrow(accent))
  content((9.42, 4.92), anchor: "center", tiny(text(fill: accent)[演绎]))

  line((11.85, 4.00), (11.85, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
  content((12.45, 3.44), anchor: "center", tiny(text(fill: accent)[受控测量]))

  line((9.77, 2.24), (9.08, 2.24), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((9.42, 2.52), anchor: "center", tiny(text(fill: okcol)[检验]))

  line((7.00, 2.88), (7.00, 4.00), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((6.25, 3.44), anchor: "center", tiny(text(fill: okcol)[迭代修正]))

  // 底部学术诚信与工具使用准则横幅
  unit(draw, (0, 0.10), (W, 1.05),
    align(center)[*学术诚信与大模型辅助底线*\
      #tiny[概念辨析、报错解读与文档检索可借助外部工具；提交的每一行代码与实验数据必须亲自实现核验并承担全部工程责任]],
    bg: grey, c: ink, w: 0.8pt)
})
