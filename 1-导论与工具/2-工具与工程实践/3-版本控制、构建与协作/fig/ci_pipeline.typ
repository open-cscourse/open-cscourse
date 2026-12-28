// 短周期特性分支、拉取请求代码评审与持续集成门禁流水线示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左上 开发者本地环境
  unit(draw, (0, 3.35), (3.15, 5.55),
    tiny[*本地短周期特性分支*\ `feat/sparse-op`\ #v(2pt) 拆解单一职责原子提交\ 预提交钩子自动格式化\ 补充新增边界单元测试],
    bg: white, c: ink, w: 0.85pt)

  line((3.15, 4.45), (3.85, 4.45), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.50, 4.82), anchor: "center", align(center, tiny(text(fill: accent)[发起\ PR])))

  // 右上 干净容器持续集成流水线
  rect((3.85, 3.15), (W, 5.85), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(95%))
  content((9.02, 5.56), anchor: "center", text(fill: accent)[*持续集成隔离容器门禁（每次推送自动拉起干净环境）*])

  unit(draw, (4.10, 3.40), (7.12, 5.22),
    tiny[*第一关 静态分析门禁*\ 格式校验消除排版噪声\ 语法树与数据流静态扫描\ 拦截未初始化与类型失配\ 开启 `-Werror` 零警告],
    new: true, w: 0.8pt)

  unit(draw, (7.52, 3.40), (10.54, 5.22),
    tiny[*第二关 确定性构建门禁*\ 按锁文件还原精确依赖\ 共享远程内容哈希缓存\ 跨编译器与操作系统矩阵\ 验证全量增量链接通过],
    new: true, w: 0.8pt)

  unit(draw, (10.94, 3.40), (13.95, 5.22),
    tiny[*第三关 自动化回归门禁*\ 运行单元与集成测试集\ 动态内存越界与竞态检查\ 核对关键算子性能基线\ 校验新增代码测试覆盖],
    new: true, w: 0.8pt)

  line((7.12, 4.31), (7.52, 4.31), stroke: 0.8pt + accent, mark: arrow(accent))
  line((10.54, 4.31), (10.94, 4.31), stroke: 0.8pt + accent, mark: arrow(accent))

  // 下排 失败反馈、人工评审与主干保护
  unit(draw, (0, 0.85), (4.35, 2.35),
    tiny[*红灯阻断与结构化诊断反馈*\ 任一门禁失败立即禁止合入主干\ 精确回传报错行号与复现容器镜像],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  unit(draw, (4.95, 0.85), (9.45, 2.35),
    tiny[*异步同行代码评审（Code Review）*\ 机器替人审格式，人工聚焦架构契约\ 审查并发边界、错误处理与可读性],
    bg: white, c: accent, w: 0.85pt)

  unit(draw, (10.05, 0.85), (W, 2.35),
    tiny[*受保护主干分支 `main`*\ 禁止开发者直接强推绕过检查\ 绿灯且获批后原子合入并归档产物],
    bg: okc.lighten(90%), c: okc, w: 0.85pt)

  // 连接箭头
  line((5.60, 3.15), (2.40, 2.35), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  content((3.10, 2.86), anchor: "center", tiny(text(fill: warn)[任一门禁失败]))
  line((1.55, 2.35), (1.55, 3.35), stroke: 0.8pt + warn, mark: arrow(warn))
  content((0.85, 2.85), anchor: "center", tiny(text(fill: warn)[本地追加修复]))

  line((12.20, 3.15), (7.60, 2.35), stroke: 0.85pt + okc, mark: arrow(okc))
  content((11.35, 2.66), anchor: "center", tiny(text(fill: okc)[三道机器门禁全绿]))

  line((9.45, 1.60), (10.05, 1.60), stroke: 0.85pt + okc, mark: arrow(okc))
  content((9.75, 1.92), anchor: "center", tiny(text(fill: okc)[批准]))

  content((W / 2, 0.22), anchor: "center",
    small[自动化静态检查与隔离容器回归测试将机械缺陷挡在评审之前，保障多人高频合入下主干分支始终可编译可运行])
})
