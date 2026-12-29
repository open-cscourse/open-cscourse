// 9.1.3 Bell-LaPadula 与 Biba 对偶多级安全格及语言级显式/隐式污点信息流控制机理图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 13.96 cm，左半部 7.20 cm（双安全格），右半部 6.38 cm（语言级 IFC 与无干扰性）

  // 左半部：对偶多级安全格
  rect((0, 0.08), (7.20, 6.32), radius: 0.12, fill: accent.lighten(97%), stroke: 0.9pt + accent)
  content((3.60, 6.00), anchor: "center", text(fill: accent)[*强制访问控制（MAC）两大对偶多级安全格*])

  // Bell-LaPadula 保密格（x = 0.18..3.48）
  rect((0.18, 0.26), (3.48, 5.62), radius: 0.10, fill: white, stroke: 0.8pt + accent)
  content((1.83, 5.32), anchor: "center", small(text(fill: accent)[*Bell-LaPadula 保密格*]))
  content((1.83, 4.98), anchor: "center", tiny[信息仅许自低密向高密流])

  unit(draw, (0.38, 3.92), (3.28, 4.64), align(center)[#tiny[*绝密级 TopSecret*]], bg: warn.lighten(90%), c: warn)
  unit(draw, (0.38, 2.54), (3.28, 3.30), align(center)[#tiny[*当前主体 Secret 进程*]], new: true)
  unit(draw, (0.38, 1.16), (3.28, 1.88), align(center)[#tiny[*公开级 Public 文件*]], bg: ok.lighten(90%), c: ok)

  line((1.20, 1.88), (1.20, 2.54), stroke: 0.85pt + ok, mark: arrow(ok))
  content((1.12, 2.21), anchor: "east", tiny(text(fill: ok)[读低密]))
  line((1.20, 3.30), (1.20, 3.92), stroke: 0.85pt + ok, mark: arrow(ok))
  content((1.12, 3.61), anchor: "east", tiny(text(fill: ok)[写高密]))

  line((2.42, 3.30), (2.42, 3.92), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((2.50, 3.61), anchor: "west", tiny(text(fill: warn)[禁上读]))
  line((2.42, 2.54), (2.42, 1.88), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((2.50, 2.21), anchor: "west", tiny(text(fill: warn)[禁下写]))

  content((1.83, 0.68), anchor: "center", align(center, tiny[阻断高密进程内木马\ 向公开文件降级泄密]))

  // Biba 完整性格（x = 3.72..7.02）
  rect((3.72, 0.26), (7.02, 5.62), radius: 0.10, fill: white, stroke: 0.8pt + ok)
  content((5.37, 5.32), anchor: "center", small(text(fill: ok)[*Biba 完整性格（对偶）*]))
  content((5.37, 4.98), anchor: "center", tiny[数据仅许自高信向低信流])

  unit(draw, (3.92, 3.92), (6.82, 4.64), align(center)[#tiny[*内核配置 高完整级*]], bg: ok.lighten(90%), c: ok)
  unit(draw, (3.92, 2.54), (6.82, 3.30), align(center)[#tiny[*当前主体 App 中完整*]], new: true)
  unit(draw, (3.92, 1.16), (6.82, 1.88), align(center)[#tiny[*外部脏输入 低完整级*]], bg: warn.lighten(90%), c: warn)

  line((4.74, 3.92), (4.74, 3.30), stroke: 0.85pt + ok, mark: arrow(ok))
  content((4.66, 3.61), anchor: "east", tiny(text(fill: ok)[读高信]))
  line((4.74, 2.54), (4.74, 1.88), stroke: 0.85pt + ok, mark: arrow(ok))
  content((4.66, 2.21), anchor: "east", tiny(text(fill: ok)[写低信]))

  line((5.96, 3.30), (5.96, 3.92), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((6.04, 3.61), anchor: "west", tiny(text(fill: warn)[禁上写]))
  line((5.96, 2.54), (5.96, 1.88), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((6.04, 2.21), anchor: "west", tiny(text(fill: warn)[禁下读]))

  content((5.37, 0.68), anchor: "center", align(center, tiny[防止采信脏输入及\ 污染高完整核心配置]))

  // 右半部：语言级信息流控制（显式流、隐式流、无干扰性与隐蔽信道边界）
  rect((7.58, 0.08), (13.96, 6.32), radius: 0.12, fill: grey.lighten(38%), stroke: 0.9pt + ink)
  content((10.77, 6.00), anchor: "center", text(fill: ink)[*语言级信息流控制（IFC）与无干扰性*])

  unit(draw, (7.78, 4.52), (13.76, 5.64),
    align(center)[#small(text(fill: warn)[*显式信息流（Explicit Flow）赋值泄密*])\
      #tiny[语句 `pub_out = secret_key` 直接拷贝高密值\ 因 `HIGH > LOW` 被安全类型检查当场拦截]],
    bg: warn.lighten(93%), c: warn)

  unit(draw, (7.78, 2.86), (13.76, 4.32),
    align(center)[#small(text(fill: warn)[*隐式信息流（Implicit Flow）分支泄密*])\
      #tiny[分支 `if (secret_bit) pub_out = 1` 虽赋常量\
        进入分支时程序计数器 `pc_label` 升为 `HIGH`\
        因 `max(pc_label, 常量) > LOW` 被静态阻断]],
    bg: warn.lighten(93%), c: warn)

  unit(draw, (7.78, 1.54), (13.76, 2.62),
    align(center)[#small(text(fill: ok)[*形式化安全性质“无干扰性”*])\
      #tiny[任意变动 `HIGH` 高密输入，绝不改变\ `LOW` 低密观察者可见的任何程序正常输出]],
    bg: ok.lighten(91%), c: ok)

  line((10.77, 2.86), (10.77, 2.62), stroke: 0.85pt + ok, mark: arrow(ok))

  unit(draw, (7.78, 0.24), (13.76, 1.32),
    align(center)[#tiny(text(fill: gold)[*软件 IFC 边界*\ 执行耗时差异与缓存争用构成隐蔽信道\ 需由 9.1.6 硬件与微结构级防护接续治理])],
    bg: white, c: gold, w: 0.8pt)
})
