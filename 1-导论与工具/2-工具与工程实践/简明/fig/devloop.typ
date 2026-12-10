// 开发是一个反馈循环。stage 0 循环本身，1 构建，2 版本控制，3 差分测试，4 调试，5 模拟器。
// stage 1 到 5 左边画一个小循环并标出相关的那一段，右边画这一段的细节。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let stage = int(sys.inputs.at("stage", default: "0"))
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let light = accent.lighten(88%)
#let mk(c) = (end: ">", fill: c, scale: 0.65)
#let P(r, a) = (r * calc.cos(a * 1deg), r * calc.sin(a * 1deg))
#let add(p, q) = (p.at(0) + q.at(0), p.at(1) + q.at(1))
#let bx(a, b, label, fl: white, sc: ink, sz: 9pt, w: 1.2pt) = {
  import draw: *
  rect(a, b, fill: fl, stroke: w + sc, radius: 0.1)
  content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), text(size: sz, fill: sc, label))
}
// 四个结点顺时针：编辑（上）、构建（右）、运行（下）、检查（左）。hl 是要标出的结点编号。
#let names = ([编辑], [构建], [运行], [检查])
#let loop(c, R, hl: none, sc: 1.0, tools: none) = {
  import draw: *
  let angs = (90, 0, -90, 180)
  for k in range(4) {
    let a0 = angs.at(k) - 16
    let a1 = angs.at(k) - 90 + 16
    arc(add(c, P(R, a0)), start: a0 * 1deg, stop: a1 * 1deg, radius: R, stroke: 1.5pt + ink, mark: mk(ink))
  }
  for (k, n) in names.enumerate() {
    let p = add(c, P(R, angs.at(k)))
    let on = hl != none and k in hl
    let hw = 0.75 * sc
    let hh = 0.38 * sc
    rect(add(p, (-hw, -hh)), add(p, (hw, hh)), radius: 0.1,
      fill: if on { accent.lighten(70%) } else { white }, stroke: (if on { 1.6pt } else { 1.2pt }) + (if on { accent } else { ink }))
    content(p, text(size: 9pt * sc, weight: if on { "bold" } else { "regular" }, n))
    if tools != none {
      let t = tools.at(k)
      let q = add(c, P(R + 1.05, angs.at(k)))
      let anc = ("south", "west", "north", "east").at(k)
      content(add(c, P(R + (0.5, 0.95, 0.5, 0.95).at(k) * sc, angs.at(k))), anchor: anc, text(size: 7.5pt, fill: accent, t))
    }
  }
}
#canvas(length: 0.8cm, {
  import draw: *
  if stage == 0 {
    loop((0, 0), 2.6, tools: ([编辑器、Shell], [make、编译器], [真机或模拟器], [测试、调试器]))
    content((0, 0.3), [转一圈的时间])
    content((0, -0.3), [决定一天能试几次])
    // 下方：版本控制给每一圈拍快照
    let y = -4.6
    for i in range(6) {
      let x = -3.0 + i * 1.2
      circle((x, y), radius: 0.22, fill: accent.lighten(60%), stroke: 1pt + accent)
      if i > 0 { line((x - 0.98, y), (x - 0.22, y), stroke: 1pt + accent) }
    }
    content((0, y - 0.65), text(size: 7.5pt, fill: accent)[版本控制给转过的圈拍下快照])
  } else {
    // 左边的小循环
    let hl = (none, (1,), (0,), (3,), (3, 0), (2,)).at(stage)
    loop((0, 0), 1.6, hl: hl, sc: 0.85)
    let x0 = 3.6
    if stage == 1 {
      // make 的依赖图：main.c 改了，只重做 main.o 和 prog
      let node(p, lab, st) = {
        let (fl, sc) = if st == 2 { (accent.lighten(55%), accent) } else if st == 1 { (light, accent) } else { (luma(240), luma(140)) }
        bx(add(p, (-0.95, -0.35)), add(p, (0.95, 0.35)), lab, fl: fl, sc: if st == 0 { luma(120) } else { sc }, sz: 8pt)
      }
      let pos = (
        "main.c": (x0 + 1.0, -1.6), "util.h": (x0 + 3.4, -1.6), "util.c": (x0 + 5.8, -1.6),
        "main.o": (x0 + 2.2, 0), "util.o": (x0 + 4.6, 0), "prog": (x0 + 3.4, 1.6),
      )
      let deps = (("main.o", "main.c"), ("main.o", "util.h"), ("util.o", "util.h"), ("util.o", "util.c"),
                  ("prog", "main.o"), ("prog", "util.o"))
      for (a, b) in deps {
        let on = a in ("main.o", "prog") and b in ("main.c", "main.o")
        line(add(pos.at(b), (0, 0.35)), add(pos.at(a), (0, -0.35)),
          stroke: (if on { 1.4pt } else { 1pt }) + (if on { accent } else { luma(140) }), mark: mk(if on { accent } else { luma(140) }))
      }
      let st = ("main.c": 2, "util.h": 0, "util.c": 0, "main.o": 1, "util.o": 0, "prog": 1)
      for (k, p) in pos { node(p, raw(k), st.at(k)) }
      content((x0 + 3.4, -2.55), text(size: 7.5pt)[改了 main.c（深色），只需重做浅色的两步])
      content((x0 + 3.4, 2.55), text(size: 7.5pt)[箭头从被依赖的文件指向由它生成的文件])
    } else if stage == 2 {
      // 提交历史：main 上 c1 到 c4，从 c2 分出 c5、c6，c7 合并
      let cs = ("c1": (x0, 0), "c2": (x0 + 1.3, 0), "c3": (x0 + 2.6, 0), "c4": (x0 + 3.9, 0),
                "c5": (x0 + 2.6, -1.3), "c6": (x0 + 3.9, -1.3), "c7": (x0 + 5.2, 0))
      let par = (("c2", "c1"), ("c3", "c2"), ("c4", "c3"), ("c5", "c2"), ("c6", "c5"), ("c7", "c4"), ("c7", "c6"))
      for (a, b) in par {
        line(cs.at(a), cs.at(b), stroke: 1.1pt + ink, mark: (end: ">", fill: ink, scale: 0.5))
      }
      for (k, p) in cs {
        circle(p, radius: 0.32, fill: if k == "c7" { accent.lighten(55%) } else { white }, stroke: 1.2pt + accent)
        content(p, text(size: 7.5pt, fill: accent, k))
      }
      // 分支名只是指向某个提交的标签
      bx((x0 + 4.6, 1.0), (x0 + 5.8, 1.6), raw("main"), sc: accent, fl: light, sz: 8pt)
      line((x0 + 5.2, 1.0), (x0 + 5.2, 0.35), stroke: 1pt + accent, mark: mk(accent))
      bx((x0 + 4.6, -2.6), (x0 + 6.2, -2.0), raw("feature"), sc: accent, fl: light, sz: 8pt)
      line((x0 + 4.6, -2.3), (x0 + 4.15, -1.55), stroke: 1pt + accent, mark: mk(accent))
      content((x0 + 2.6, -3.1), text(size: 7.5pt)[每个提交是一份完整的快照，箭头指向它的父提交])
      content((x0 + 6.4, -2.3), anchor: "west", text(size: 7.5pt, fill: accent)[分支名只是一个标签])
    } else if stage == 3 {
      // 差分测试：被测实现与参考模型逐条比对
      let cols = ((x0 + 1.5, [被测的实现]), (x0 + 5.9, [参考模型]))
      for (x, lab) in cols { content((x, 2.2), text(weight: "bold", size: 8pt, lab)) }
      for i in range(5) {
        let y = 1.4 - i * 0.8
        let badrow = i == 3
        for (x, _) in cols {
          bx((x - 1.45, y - 0.28), (x + 1.45, y + 0.28), [第 #(i + 1) 条之后的状态], sz: 7pt,
            sc: if badrow and x < x0 + 3 { bad } else { ink })
        }
        line((x0 + 2.95, y), (x0 + 4.45, y), stroke: 0.9pt + (if badrow { bad } else { accent }), mark: (start: ">", end: ">", fill: if badrow { bad } else { accent }, scale: 0.5))
        content((x0 + 3.7, y + 0.2), text(size: 6.5pt, fill: if badrow { bad } else { accent }, if badrow { [不一致] } else { [一致] }))
      }
      content((x0 + 3.7, -2.6), text(size: 7.5pt)[每执行一步就比较一次，第一处不一致就是出错的地方])
    } else if stage == 4 {
      // 缺陷、错误、失效
      let ys = 0.2
      let pts = ((x0 + 0.9, [缺陷], [代码里写错的那一行]), (x0 + 4.4, [错误], [某个状态第一次变错]),
                 (x0 + 7.9, [失效], [用户看到错的结果]))
      for (i, (x, n, d)) in pts.enumerate() {
        let c = if i == 2 { bad } else { ink }
        bx((x - 1.0, ys - 0.4), (x + 1.0, ys + 0.4), n, sc: c, fl: if i == 2 { bad.lighten(85%) } else { white })
        content((x, ys - 0.8), text(size: 7pt, d))
        if i > 0 { line((x - 2.5, ys), (x - 1.0, ys), stroke: 1.2pt + ink, mark: mk(ink)) }
      }
      content((x0 + 6.15, ys + 0.2), anchor: "south", text(size: 7pt)[传播])
      content((x0 + 2.65, ys + 0.2), anchor: "south", text(size: 7pt)[触发])
      // 调试往回找
      bezier((x0 + 7.9, ys + 0.45), (x0 + 0.9, ys + 0.45), (x0 + 6.2, ys + 2.3), (x0 + 2.6, ys + 2.3),
        stroke: (paint: accent, thickness: 1.3pt, dash: "dashed"), mark: mk(accent))
      content((x0 + 4.4, ys + 2.05), text(size: 7.5pt, fill: accent)[调试沿着这条链往回找])
      // 断言
      line((x0 + 4.4, ys - 1.15), (x0 + 4.4, ys - 1.7), stroke: 1.2pt + accent, mark: (start: ">", fill: accent, scale: 0.6))
      content((x0 + 4.4, ys - 2.0), text(size: 7.5pt, fill: accent)[断言在错误刚出现时就停下])
    } else if stage == 5 {
      // 各种运行方式每秒能执行的指令数，横轴取对数
      let rows = (([真机], 3e9, [每秒数十亿条]), ([模拟器，即时编译], 5e8, [每秒数亿条]),
                  ([模拟器，解释执行], 5e7, [每秒数千万条]), ([周期级体系结构模拟器], 2e5, [每秒数十万条]),
                  ([RTL 仿真一个复杂的核], 1e4, [每秒数千到数万个周期]))
      let lg(v) = calc.log(v / 1e3, base: 10) * 1.0
      for (i, (n, v, s)) in rows.enumerate() {
        let y = 1.6 - i * 0.8
        content((x0 + 3.2, y), anchor: "east", text(size: 8pt, n))
        rect((x0 + 3.4, y - 0.25), (x0 + 3.4 + lg(v), y + 0.25), stroke: none,
          fill: if i == 0 { luma(170) } else { accent.lighten(20% + i * 10%) })
        content((x0 + 3.5 + lg(v), y), anchor: "west", text(size: 7pt, s))
      }
      content((x0 + 5.5, -2.6), text(size: 7.5pt)[横轴取对数，每一格相差十倍；越往下越慢，也看得越细])
    }
  }
})
