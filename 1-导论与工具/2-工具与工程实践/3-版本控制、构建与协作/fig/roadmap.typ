// 1.2.3 版本控制、构建与协作开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.22 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 1.2.1 模块化增量开发与 1.2.2 命令行容器环境）*\
      #small[多人并发演进百万行跨语言系统时，如何精确追溯源码变更、守护主干质量并实现秒级确定性增量构建]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、状态与历史追溯], [*内容寻址与历史图*],
      [不可变对象与哈希寻址 \ 轻量分支指针状态流转 \ 三路合并变基与二分排错]),
    (1 * (bw + gap), [二、主干与协作防线], [*代码评审与持续集成*],
      [短周期分支与原子提交 \ 格式化与编译前静态检查 \ 隔离容器回归测试门禁]),
    (2 * (bw + gap), [三、编译与缓存加速], [*依赖图与增量构建*],
      [目标输入依赖有向无环图 \ 时间戳重编与头文件追踪 \ 元构建与内容哈希缓存]),
    (3 * (bw + gap), [四、依赖与混合交付], [*版本锁定与跨语言*],
      [语义化版本号兼容契约 \ 传递依赖求解与锁文件 \ 原生扩展绑定与轮子打包]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([协同\ 合入], [自动\ 编译], [封装\ 交付])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑大型工程实验与开源交付])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 1.2.4 调试、1.2.5 测试方法与 2.4 编译链接*\
      #small[可复现历史快照、持续集成门禁与确定性构建图，共同奠定后续缺陷调试、自动化测试与编译链接的工程底座]],
    new: false, w: 0.85pt)
})
