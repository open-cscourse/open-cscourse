// 性质测试反例收缩（Shrinking）与覆盖率引导灰盒模糊测试反馈闭环图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 上半部：性质测试与最小反例自动收缩
  rect((0, 3.55), (W, 5.98), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((W / 2, 5.65), anchor: "center", [*性质测试（Property-based Testing）的随机证伪与最小反例收缩*])

  unit(draw, (0.24, 3.82), (3.36, 5.25),
    tiny[*声明通用不变量*\ 编解码往返恒等性质\ `dec(enc(x)) == x`\ 覆盖全体合法输入域],
    new: true, w: 0.82pt)

  unit(draw, (3.86, 3.82), (6.98, 5.25),
    tiny[*随机生成器命中失败*\ 撞出冗长原始失败样本\ `[7, 7, ..., 7, 4, 2]`\ 含大量无关干扰元素],
    bg: warn.lighten(92%), c: warn, w: 0.82pt)

  unit(draw, (7.48, 3.82), (10.60, 5.25),
    tiny[*结构化贪心收缩器*\ 试探删减片段与缩小数值\ 仅保留仍触发同一断言的\ 更简候选输入继续迭代],
    bg: white, c: accent, w: 0.82pt)

  unit(draw, (11.10, 3.82), (13.96, 5.25),
    tiny[*极简反例（Minimal）*\ 收敛至不可再缩减边界\ `9` 个连续 `0`\ 直指单块计数上限溢出],
    bg: okcol.lighten(92%), c: okcol, w: 0.85pt)

  line((3.39, 4.53), (3.83, 4.53), stroke: 0.82pt + ink, mark: arrow(ink))
  line((7.01, 4.53), (7.45, 4.53), stroke: 0.82pt + warn, mark: arrow(warn))
  line((10.63, 4.53), (11.07, 4.53), stroke: 0.85pt + okcol, mark: arrow(okcol))

  // 下半部：覆盖率引导模糊测试（Coverage-guided Fuzzing）
  rect((0, 0.15), (W, 3.32), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((W / 2, 3.00), anchor: "center", text(fill: accent)[*覆盖率引导灰盒模糊测试（AFL / libFuzzer）进化反馈闭环*])

  unit(draw, (0.24, 1.38), (3.16, 2.62),
    tiny[*种子语料库（Corpus）*\ 保存曾解锁新控制流边的\ 高价值输入样本集合],
    new: true, w: 0.85pt)

  unit(draw, (3.68, 1.38), (6.60, 2.62),
    tiny[*字节与结构变异器*\ 位翻转、边界整数替换\ 算术增减与种子交叉拼接],
    bg: white, c: ink, w: 0.8pt)

  unit(draw, (7.12, 1.38), (10.52, 2.62),
    tiny[*插桩待测目标程序*\ 记录基本块转移边命中桶\ `(prev >> 1) ^ curr`],
    new: true, w: 0.85pt)

  unit(draw, (11.04, 1.82), (13.96, 2.68),
    tiny[*崩溃与违例归档库*\ 捕获内存越界断言失败],
    bg: warn.lighten(92%), c: warn, w: 0.82pt)

  unit(draw, (11.04, 0.74), (13.96, 1.60),
    tiny[*边覆盖位图判别器*\ 对比历史全局命中桶位图],
    bg: white, c: accent, w: 0.8pt)

  line((3.19, 2.00), (3.65, 2.00), stroke: 0.82pt + ink, mark: arrow(ink))
  line((6.63, 2.00), (7.09, 2.00), stroke: 0.82pt + ink, mark: arrow(ink))
  line((10.55, 2.25), (11.01, 2.25), stroke: 0.85pt + warn, mark: arrow(warn))
  line((10.55, 1.75), (11.01, 1.25), stroke: 0.82pt + accent, mark: arrow(accent))

  // 反馈回边：发现新边则晋升加入种子语料库
  line((11.04, 0.94), (1.70, 0.94), (1.70, 1.35), stroke: 0.9pt + okcol, mark: arrow(okcol))
  content((6.35, 0.52), anchor: "center",
    tiny(text(fill: okcol)[*发现新转移边或新命中计数桶时，将该变异样本晋升入库驱动下一代深层探索*]))
})
