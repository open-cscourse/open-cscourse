// 6.2.4 串联 Adapter、前缀调优与 LoRA 低秩旁路及原位合并对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.40
  let gap = 0.48
  let W = 3 * cw + 2 * gap  // 14.16 cm

  // 三个外框容器
  rect((0, 0.05), (cw, 6.30), radius: 0.12, stroke: 0.8pt + ink.lighten(35%), fill: white)
  rect((cw + gap, 0.05), (2 * cw + gap, 6.30), radius: 0.12, stroke: 0.8pt + ink.lighten(35%), fill: white)
  rect((2 * (cw + gap), 0.05), (W, 6.30), radius: 0.12, stroke: 0.95pt + accent, fill: accent.lighten(96%))

  // === 左栏 串联瓶颈 Adapter ===
  let x1 = cw / 2
  content((x1, 5.95), anchor: "center", [*串联瓶颈 Adapter*])
  unit(draw, (0.42, 4.96), (cw - 0.42, 5.56), tiny[上层输出激活 $y$], bg: white, w: 0.75pt)
  unit(draw, (0.35, 3.45), (cw - 0.35, 4.58),
    tiny[*可训瓶颈模块（串联插入）*\ 降维 $W_"down"$ 与非线性激活\ 升维 $W_"up"$ 加残差跳跃连接],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)
  line((x1, 4.58), (x1, 4.96), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (0.35, 2.22), (cw - 0.35, 3.08),
    tiny[*冻结预训练线性层 $W_0$*\ $d_"out" times d_"in"$（不存梯度）],
    bg: grey, c: ink, w: 0.8pt)
  line((x1, 3.08), (x1, 3.45), stroke: 0.8pt + ink, mark: arrow(ink))
  unit(draw, (0.42, 1.32), (cw - 0.42, 1.86), tiny[输入隐状态向量 $x$], bg: white, w: 0.75pt)
  line((x1, 1.86), (x1, 2.22), stroke: 0.8pt + ink, mark: arrow(ink))
  unit(draw, (0.26, 0.22), (cw - 0.26, 1.12),
    tiny(text(fill: warn)[*局限* 存在非线性激活无法合并\ 增加串行深度与线上推理延迟]),
    bg: warn.lighten(94%), c: warn, w: 0.75pt)

  // === 中栏 软提示与前缀调优 ===
  let ox2 = cw + gap
  let x2 = ox2 + cw / 2
  content((x2, 5.95), anchor: "center", [*软提示与前缀调优*])
  unit(draw, (ox2 + 0.32, 4.78), (ox2 + cw - 0.32, 5.56),
    tiny[*冻结自注意力层*\ 联合关注虚拟前缀与真实词元],
    bg: grey, c: ink, w: 0.8pt)
  unit(draw, (ox2 + 0.26, 2.95), (ox2 + 2.12, 4.38),
    tiny[*可训虚拟前缀*\ $[P_K, P_V]$\ 连续软向量\ （长 $L_p$）],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)
  unit(draw, (ox2 + 2.26, 2.95), (ox2 + cw - 0.26, 4.38),
    tiny[*真实输入序列*\ $[K_x, V_x]$\ 上下文词元\ （长 $T$）],
    bg: white, c: ink, w: 0.8pt)
  line((ox2 + 1.19, 4.38), (ox2 + 1.60, 4.78), stroke: 0.8pt + warn, mark: arrow(warn))
  line((ox2 + 3.21, 4.38), (ox2 + 2.80, 4.78), stroke: 0.8pt + ink, mark: arrow(ink))
  unit(draw, (ox2 + 0.32, 1.52), (ox2 + cw - 0.32, 2.56),
    tiny[冻结词嵌入与全部投影矩阵\ 仅对前端 $L_p$ 个虚拟向量更新梯度],
    bg: grey, c: ink.lighten(20%), w: 0.75pt)
  line((x2, 2.56), (x2, 2.95), stroke: 0.8pt + ink, mark: arrow(ink))
  unit(draw, (ox2 + 0.26, 0.22), (ox2 + cw - 0.26, 1.12),
    tiny(text(fill: warn)[*局限* 挤占有效上下文窗口长度\ 每步解码多读前缀键值缓存]),
    bg: warn.lighten(94%), c: warn, w: 0.75pt)

  // === 右栏 低秩适配 LoRA 与原位合并 ===
  let ox3 = 2 * (cw + gap)
  let x3 = ox3 + cw / 2
  content((x3, 5.95), anchor: "center", text(fill: accent)[*低秩适配 LoRA（并联可合并）*])

  unit(draw, (ox3 + 0.42, 5.02), (ox3 + cw - 0.42, 5.56),
    tiny[$y = W_0 x + (alpha / r) B (A x)$], bg: white, c: accent, w: 0.85pt)

  unit(draw, (ox3 + 0.24, 2.92), (ox3 + 1.98, 4.52),
    tiny[*冻结主干*\ $W_0$\ $d_"out" times d_"in"$\ 零梯度状态],
    bg: grey, c: ink, w: 0.8pt)

  unit(draw, (ox3 + 2.14, 3.82), (ox3 + cw - 0.22, 4.58),
    tiny[*升维 $B$* ($d_"out" times r$)\ 初始全零 $B = 0$],
    new: true, w: 0.85pt)
  unit(draw, (ox3 + 2.14, 2.86), (ox3 + cw - 0.22, 3.62),
    tiny[*降维 $A$* ($r times d_"in"$)\ 高斯随机初始化],
    new: true, w: 0.85pt)
  line((ox3 + 3.16, 3.62), (ox3 + 3.16, 3.82), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (ox3 + 0.72, 2.06), (ox3 + cw - 0.72, 2.54), tiny[输入向量 $x$ ($r << d$)], bg: white, w: 0.75pt)
  line((ox3 + 1.45, 2.54), (ox3 + 1.11, 2.92), stroke: 0.8pt + ink, mark: arrow(ink))
  line((ox3 + 2.85, 2.54), (ox3 + 3.16, 2.86), stroke: 0.8pt + accent, mark: arrow(accent))
  line((ox3 + 1.11, 4.52), (ox3 + 1.65, 5.02), stroke: 0.8pt + ink, mark: arrow(ink))
  line((ox3 + 3.16, 4.58), (ox3 + 2.75, 5.02), stroke: 0.8pt + accent, mark: arrow(accent))

  line((x3, 2.06), (x3, 1.38), stroke: 0.85pt + ok_c, mark: arrow(ok_c))
  content((x3 + 0.12, 1.72), anchor: "west", tiny(text(fill: ok_c)[部署前离线相加]))
  unit(draw, (ox3 + 0.22, 0.22), (ox3 + cw - 0.22, 1.35),
    tiny(text(fill: ok_c)[*原位合并* $W_"merged" = W_0 + (alpha / r) B A$\ 第 0 步零扰动，线上推理*零额外延迟*]),
    bg: ok_c.lighten(90%), c: ok_c, w: 0.85pt)
})
