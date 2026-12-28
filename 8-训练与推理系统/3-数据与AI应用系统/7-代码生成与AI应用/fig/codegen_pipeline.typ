// 8.3.7 代码生成全栈机理图（上层 FIM 百毫秒补全，下层仓库级 AST 上下文组装与容器沙箱执行自修复闭环）
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上层框 编辑器实时中间填充（FIM）低延迟补全 (y: 5.05 .. 7.85)
  rect((0.0, 5.05), (14.2, 7.85), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((7.1, 7.53), anchor: "center", text(weight: "bold", fill: accent, [形态 A  编辑器实时中间填充（FIM）百毫秒补全路径]))

  unit(draw, (0.25, 5.28), (4.35, 7.20), bg: white, c: accent, [
    #small[*光标处首尾切分*]\
    #tiny[`Prefix` 前序变量与函数头\ 光标待填槽 `[光标]`\ `Suffix` 后序返回契约]
  ])

  line((4.35, 6.24), (4.85, 6.24), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (4.85, 5.28), (9.35, 7.20), bg: accent.lighten(92%), c: accent, [
    #small[*PSM 自回归序列重排*]\
    #tiny[`<PRE> 前缀 <SUF> 后缀 <MID>`\ `<MID>` 之后同时感知上下文首尾\ 避免单向生成违背尾部返回类型]
  ])

  line((9.35, 6.24), (9.85, 6.24), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (9.85, 5.28), (13.95, 7.20), bg: white, c: okc, [
    #small[*低延迟推理引擎加速*]\
    #tiny[8.2.2 连续键入复用前缀缓存\ 8.2.3 投机解码多词并行验证\ 补全延迟压入 `100-200 ms`]
  ])

  // 下层框 仓库级软件工程智能体与执行反馈自修复闭环 (y: 0.0 .. 4.70)
  rect((0.0, 0.0), (14.2, 4.70), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((7.1, 4.38), anchor: "center", text(weight: "bold", fill: amb, [形态 B  仓库级 AST 符号上下文组装与沙箱执行反馈自我修复闭环]))

  unit(draw, (0.25, 2.05), (3.45, 3.98), bg: white, c: amb, [
    #small[*1. 跨文件 AST 骨架*]\
    #tiny[2.4.1 提取导入与调用图\ 保留被调用类与函数签名\ 折叠无关函数体省预算]
  ])

  line((3.45, 3.01), (3.85, 3.01), stroke: 0.85pt + amb, mark: arrow(amb))

  unit(draw, (3.85, 2.05), (7.05, 3.98), bg: white, c: amb, [
    #small[*2. 增量差异补丁*]\
    #tiny[8.3.5 混合检索定位文件\ 输出唯一锚点查找替换块\ 免重写千行文件防篡改]
  ])

  line((7.05, 3.01), (7.45, 3.01), stroke: 0.85pt + amb, mark: arrow(amb))

  unit(draw, (7.45, 2.05), (10.75, 3.98), bg: amb.lighten(92%), c: amb, [
    #small[*3. 容器沙箱验证*]\
    #tiny[4.1.13 隔离网络与配额\ 并发编译与静态类型检查\ 跑目标单测与回归套件]
  ])

  line((10.75, 3.01), (11.15, 3.01), stroke: 0.85pt + okc, mark: arrow(okc))

  unit(draw, (11.15, 2.05), (13.95, 3.98), bg: okc.lighten(90%), c: okc, [
    #small[*4. 验证通过交付*]\
    #tiny[编译零告警且断言全过\ 产出可审查差异补丁\ 提交人工评审与合入]
  ])

  // 底部失败报错回流路径
  unit(draw, (3.85, 0.25), (10.75, 1.48), bg: warn.lighten(92%), c: warn, [
    #small[*执行引导测试时搜索与定向修复*]\
    #tiny[编译报错或单测失败时捕获精确行号、类型失配与堆栈轨迹回注上下文，迭代修正下一轮候选补丁]
  ])

  // 沙箱失败向下箭头 -> 修复框 -> 回到步骤 2 补丁生成
  line((9.10, 2.05), (9.10, 1.48), stroke: 0.85pt + warn, mark: arrow(warn))
  line((5.45, 1.48), (5.45, 2.05), stroke: 0.85pt + warn, mark: arrow(warn))
})
