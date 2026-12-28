// 8.3.5 类比计算机存储层次的智能体分层记忆体系与读写冲突消解架构图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左侧 短期工作记忆 (x: 0.0 .. 6.45, y: 0.0 .. 7.80)
  rect((0.0, 0.0), (6.45, 7.80), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((3.22, 7.45), anchor: "center", text(weight: "bold", fill: accent, [窗口内短期工作记忆（类比高速缓存）]))

  unit(draw, (0.25, 6.00), (6.20, 7.08), bg: okc.lighten(88%), c: okc, [
    #small[*不可变系统指令与工具契约前缀*]\
    #tiny[常驻窗口最前端，全程零修改维持键值块命中]
  ])

  unit(draw, (0.25, 4.55), (6.20, 5.75), bg: white, c: accent, [
    #small[*滑动摘要区（Rolling Summary）*]\
    #tiny[旧轮次超预算时异步折叠为结构化状态摘要\ 保留已验证结论、待办目标与关键约束条件]
  ])

  unit(draw, (0.25, 2.85), (6.20, 4.30), bg: accent.lighten(92%), c: accent, [
    #small[*最近活跃轮次与轻量文件句柄*]\
    #tiny[保留最近 $k$ 轮观察；超长日志或查询大表外置到\ 沙盒文件系统，窗口仅留 `handle=art_1` 与头部预览]
  ])

  unit(draw, (0.25, 1.45), (6.20, 2.58), bg: amb.lighten(92%), c: amb, [
    #small[*按需调入的长期记忆与本轮任务*]\
    #tiny[每轮仅检索注入少量高分记忆条目与当前用户指令]
  ])

  unit(draw, (0.25, 0.25), (6.20, 1.15), bg: white, c: ink, [
    #tiny[*外置沙盒文件存储*（按句柄分页读取，避免撑满窗口）]
  ])
  line((3.22, 2.85), (3.22, 1.15), stroke: (paint: ink, thickness: 0.75pt, dash: "dashed"), mark: arrow(ink))

  // 中间读写通道箭头
  line((6.45, 5.35), (7.65, 5.35), stroke: 0.85pt + amb, mark: arrow(amb))
  content((7.05, 5.68), anchor: "center", tiny[提炼写入])

  line((7.65, 2.25), (6.45, 2.25), stroke: 0.85pt + okc, mark: arrow(okc))
  content((7.05, 2.58), anchor: "center", tiny[按需召回])

  // 右侧 跨会话持久化外部长期记忆 (x: 7.65 .. 14.2, y: 0.0 .. 7.80)
  rect((7.65, 0.0), (14.2, 7.80), radius: 0.12, fill: soft, stroke: 0.8pt + purp)
  content((10.92, 7.45), anchor: "center", text(weight: "bold", fill: purp, [跨会话外部长期记忆（类比持久化外存）]))

  unit(draw, (7.90, 5.80), (13.95, 7.08), bg: white, c: purp, [
    #small[*1. 情景记忆（Episodic Memory）*]\
    #tiny[记录带时间戳的历史交互事件与排障轨迹摘要\ 按语义余弦相似度加时间衰减 $e^(-lambda Delta t)$ 联合检索]
  ])

  unit(draw, (7.90, 4.28), (13.95, 5.56), bg: purp.lighten(92%), c: purp, [
    #small[*2. 语义记忆（Semantic Memory）*]\
    #tiny[沉淀主谓宾结构化事实三元组与用户偏好实体表\ 依托 8.3.1 关系库或属性图支持点查与多跳关联]
  ])

  unit(draw, (7.90, 2.75), (13.95, 4.03), bg: white, c: purp, [
    #small[*3. 程序性记忆（Procedural Memory）*]\
    #tiny[固化经验证成功的标准操作流程、工具调用模板\ 与排错手册，供同类任务直接复用免于重复试错]
  ])

  unit(draw, (7.90, 0.25), (13.95, 2.45), bg: warn.lighten(93%), c: warn, [
    #small[*写入冲突检测与陈旧事实失效机制*]\
    #tiny[新事实写入（如端口由 `8080` 迁至 `9090`）时先查同主谓旧记录\ 将旧版本置为 `active=false` 并保留时间戳审计链\ 防止新旧矛盾事实同时注入窗口误导 8.3.6 智能体决策]
  ])
})
