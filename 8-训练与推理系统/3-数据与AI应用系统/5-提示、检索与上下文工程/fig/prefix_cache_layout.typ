// 8.3.5 前缀键值缓存（Prefix KV Cache）友好的上下文窗口内存布局与位置偏差规避图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半部 反面布局 (y: 4.55 .. 7.85)
  rect((0.0, 4.55), (14.2, 7.85), radius: 0.12, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((7.10, 7.53), anchor: "center", text(weight: "bold", fill: warn, [反面布局（将动态时间戳或会话随机数置于前端，触发链式块哈希雪崩失效）]))

  unit(draw, (0.25, 5.92), (3.20, 7.15), bg: warn.lighten(86%), c: warn, [
    #small[*第 0 块（动态时间）*]\
    #tiny[`now=14:02:09` 置首\ $h'_0 != h_0$ 首块失配]
  ])
  line((3.20, 6.53), (3.55, 6.53), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (3.55, 5.92), (6.85, 7.15), bg: warn.lighten(90%), c: warn, [
    #small[*静态指令块 1..250*]\
    #tiny[词元未变但前驱已变\ $H(h'_0 || B_1)$ 级联失配]
  ])
  line((6.85, 6.53), (7.20, 6.53), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (7.20, 5.92), (10.55, 7.15), bg: warn.lighten(90%), c: warn, [
    #small[*工具定义块 251..600*]\
    #tiny[数千词元 JSON 模式\ 物理键值块整段重算]
  ])
  line((10.55, 6.53), (10.90, 6.53), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (10.90, 5.92), (13.95, 7.15), bg: white, c: warn, [
    #small[*检索片段与提问*]\
    #tiny[连同前方全部静态块\ 一并执行 $O(S^2)$ 预填充]
  ])

  unit(draw, (0.25, 4.75), (13.95, 5.65), bg: white, c: warn, [
    #tiny[*系统后果* 分页键值缓存（8.2.2 块大小 16 或 32 词元）靠链式前缀哈希寻址，首块改一字符即令数万词元前缀命中率归零]
  ])

  // 下半部 规范布局 (y: 0.0 .. 4.20)
  rect((0.0, 0.0), (14.2, 4.20), radius: 0.12, fill: okc.lighten(95%), stroke: 0.8pt + okc)
  content((7.10, 3.88), anchor: "center", text(weight: "bold", fill: okc, [规范布局（不可变静态前缀置顶零重算复用，动态状态严格追加尾部并规避中段凹陷）]))

  unit(draw, (0.25, 2.15), (4.20, 3.48), bg: okc.lighten(85%), c: okc, [
    #small[*1. 静态系统指令与工具*]\
    #tiny[固定字节序与键排序\ 跨用户跨轮 100% 命中]
  ])
  line((4.20, 2.81), (4.55, 2.81), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (4.55, 2.15), (8.05, 3.48), bg: okc.lighten(88%), c: okc, [
    #small[*2. 只读资料与已提交历史*]\
    #tiny[历史轮次按追加写增长\ 会话内多轮复用键值块]
  ])
  line((8.05, 2.81), (8.40, 2.81), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (8.40, 2.15), (11.20, 3.48), bg: accent.lighten(90%), c: accent, [
    #small[*3. 本轮检索证据块*]\
    #tiny[仅对新增尾部做预填充\ 最高分证据锚定于首尾]
  ])
  line((11.20, 2.81), (11.55, 2.81), stroke: 0.8pt + amb, mark: arrow(amb))

  unit(draw, (11.55, 2.15), (13.95, 3.48), bg: amb.lighten(90%), c: amb, [
    #small[*4. 时间与提问*]\
    #tiny[时间戳与本轮指令\ 紧贴解码起点置尾]
  ])

  unit(draw, (0.25, 0.25), (6.95, 1.85), bg: white, c: okc, [
    #small[*前缀键值缓存（8.2.2）协同收益*]\
    #tiny[静态段物理键值块在显存基数树中直接命中跳过预填充\ 首词元时延（TTFT）与预填充浮点算力按命中比例大幅下降]
  ])
  unit(draw, (7.25, 0.25), (13.95, 1.85), bg: white, c: accent, [
    #small[*规避“迷失在中间”（Lost in the Middle）凹陷*]\
    #tiny[注意力对窗口首部与紧邻解码起点的尾部最敏感而中段凹陷\ 须将精排控制在少数高信噪比块并把核心证据贴近尾部提问]
  ])
})
