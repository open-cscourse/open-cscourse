// 9.1.6 侧信道与可信硬件开篇逻辑结构导图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.20
  let gap = 0.40
  let W = 4 * bw + 3 * gap  // 14.00 cm

  unit(draw, (0, 5.28), (W, 6.30),
    align(center)[*打破指令集架构抽象幻觉（承接 3.2 至 3.4 微结构与存储物理及 9.1.1 至 9.1.5 逻辑安全防线）*\
      #small[共享缓存与乱序推测将执行耗时变为跨界泄密信道，云端不可信宿主机迫使硬件亲自建立信任根与加密隔离]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.28), (bw / 2, 4.66), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、微结构时序泄密], [*计时与缓存侧信道*],
      [分支与查表算法耗时差 \ Prime+Probe 组冲突探测 \ Flush+Reload 与瞬态执行]),
    (1 * (bw + gap), [二、跨层阻断时序差], [*微结构时序信道防御*],
      [常数时间密码编程规范 \ KPTI、Retpoline 与掩码 \ 缓存路划分与散列映射]),
    (2 * (bw + gap), [三、硬件收缩可信基], [*可信启动与执行环境*],
      [芯片信任根与度量启动 \ TPM PCR 链与远程证明 \ 飞地、机密 VM 与机密 GPU]),
    (3 * (bw + gap), [四、硅片物理双刃剑], [*器件原语与数据残留*],
      [SRAM PUF 与真随机熵源 \ DRAM 低温断电冷启动 \ 闪存异地残留与密码擦除]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.44), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.96), (x + bw, 4.18),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([跨层\ 缓解], [收缩\ TCB], [下探\ 器件])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 3.07), (x_to - 0.03, 3.07), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.55), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.96), (x_last, 1.36), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.14, 1.66), anchor: "east", tiny[由被动物理侧信道延伸至主动物理干扰与容错])

  unit(draw, (0, 0.08), (W, 1.32),
    align(center)[*衔接硬件层可靠性与主动读干扰专题*\
      #tiny[DRAM 相邻行高频激活引发的主动电荷翻转攻击(9.1.7 RowHammer)，以及面向宇宙射线软错误的 ECC 纠错与冗余容错(9.1.8)]],
    new: false, w: 0.85pt)
})
