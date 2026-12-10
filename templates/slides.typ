// 幻灯片版式（方案 C）：touying 的 metropolis 主题，配色和字体与书一致。
// 标题层级：= 小节（自动生成一张目录页），== 一张幻灯片。
// meta 由 scripts/assemble_slides.py 生成：
//   (part: 篇名, chapter: (号, 名), section: (号, 名),
//    subs: ((号, 名), ...) 本节全部小节, present: (号, ...) 本文件里依次出现的小节,
//    strict: 目录页超出页面时是否报错；scripts/toc-legacy.txt 里的旧稿为 false)
#import "@preview/touying:0.8.0": *
#import themes.metropolis: *
#import "style.typ": *

// 封面：深色底，左侧一条主题色竖条，右下角是淡色的大号节号；只写清楚这份幻灯片在全书中的位置
#let cover(meta) = empty-slide(config: config-page(fill: ink, margin: 0pt))[
  #place(left + top, rect(width: 0.55em, height: 100%, fill: accent))
  #place(right + bottom, dx: -0.6em, dy: 0.55em,
    text(size: 11em, weight: "bold", fill: white.transparentize(92%),
      [#meta.chapter.at(0).#meta.section.at(0)]))
  #place(left + top, dx: 2.6em, dy: 1.6em,
    text(size: 0.85em, weight: "bold", fill: accent.lighten(35%), tracking: 0.12em)[OPEN CSCOURSE])
  #place(left + horizon, dx: 2.6em, dy: -0.4em, block(width: 75%)[
    #text(size: 0.9em, fill: white.transparentize(35%))[
      #meta.part　第 #meta.chapter.at(0) 章　#meta.chapter.at(1)]
    #v(0.9em)
    #text(size: 1.05em, weight: "bold", fill: accent.lighten(35%))[第 #meta.section.at(0) 节]
    #v(0.15em)
    #text(size: 2.6em, weight: "bold", fill: white)[#meta.section.at(1)]
    #v(0.5em)
    #line(length: 3.2em, stroke: 2.5pt + accent.lighten(20%))
  ])
]

// 每个小节开头的目录页：列出本节全部小节，当前小节用主题色并展开大纲，带页码和链接。
// 大纲优先取本小节的主题分隔页（<oc-topic>），没有的话取各幻灯片标题。
// 内容超出页面时编译失败。
#let toc-slide(meta, body) = slide(title: [第 #meta.section.at(0) 节　#meta.section.at(1)])[
  #context {
    let heads = query(heading.where(level: 1))
    let me = here().page()
    let idx = heads.position(h => h.location().page() == me)
    let start = heads.at(idx).location().page()
    let stop = if idx + 1 < heads.len() { heads.at(idx + 1).location().page() } else { 1000000 }
    let inside(x) = x.location().page() > start and x.location().page() < stop
    let topics = query(<oc-topic>).filter(inside)
    let items = if topics.len() > 0 { topics.map(t => (t.value, t.location())) } else {
      query(heading.where(level: 2)).filter(inside).map(h => (h.body, h.location()))
    }
    let ch = meta.chapter.at(0)
    let sec = meta.section.at(0)
    let entry(label, loc, color, size, weight) = {
      let num = if loc == none { [] } else { link(loc, str(loc.page())) }
      let lab = if loc == none { label } else { link(loc, label) }
      grid(columns: (1fr, auto), column-gutter: 1em,
        text(fill: color, size: size, weight: weight, lab),
        text(fill: color, size: size, num))
    }
    let rows = ()
    for (n, name) in meta.subs {
      let k = meta.present.position(p => p == n)
      let loc = if k == none or k >= heads.len() { none } else { heads.at(k).location() }
      let cur = k != none and k == idx
      rows.push(entry([#ch.#sec.#n　#name], loc, if cur { accent } else { ink },
        0.8em, if cur { "bold" } else { "regular" }))
      if cur and items.len() > 0 {
        // 大纲条目多于 8 条时分两栏排
        let cells = items.map(((t, l)) => entry(t, l, accent.darken(10%), 0.62em, "regular"))
        let cols = if cells.len() > 8 { 2 } else { 1 }
        let per = calc.ceil(cells.len() / cols)
        let columns = range(cols).map(c => stack(spacing: 0.32em, ..cells.slice(c * per, calc.min(cells.len(), (c + 1) * per))))
        rows.push(pad(left: 2.2em, grid(columns: (1fr,) * cols, column-gutter: 2em, ..columns)))
      }
    }
    let content = stack(spacing: 0.42em, ..rows)
    layout(size => {
      let h = measure(content, width: size.width).height
      if h > size.height and not meta.strict {
        // 旧稿（scripts/toc-legacy.txt）：放不下时只列小节，不展开大纲
        return stack(spacing: 0.42em, ..rows.filter(r => r.func() != pad))
      }
      if h > size.height {
        panic("目录页超出页面：第 " + str(ch) + "." + str(sec) + " 节第 " + str(idx + 1)
          + " 个小节的目录高 " + repr(h) + "，页面可用高度 " + repr(size.height)
          + "。请减少该小节的主题或幻灯片数。")
      }
      content
    })
  }
]

#let deck(meta: none, body) = {
  show: metropolis-theme.with(aspect-ratio: "16-9",
    config-colors(primary: accent, primary-light: accent.lighten(60%), secondary: ink,
      neutral-lightest: white, neutral-dark: ink, neutral-darkest: ink),
    config-info(title: [第 #meta.section.at(0) 节　#meta.section.at(1)], subtitle: none,
      author: none, date: none, institution: none),
    config-common(new-section-slide-fn: toc-slide.with(meta)))
  set text(font: sans, size: 20pt, lang: "zh", region: "cn")
  show raw: set text(font: mono)
  // 代码块默认 16pt；比页宽还宽时缩小字号（不小于 9pt）。并排、上下版式里的代码由 fit-in 整体缩放。
  show raw.where(block: true): it => layout(size => {
    let m = measure(block(text(size: 16pt, it)))
    text(size: calc.max(9pt, 16pt * calc.min(1, size.width / m.width)), it)
  })
  show strong: set text(fill: accent)
  show: styled-tables
  show table: set text(size: 16pt)
  cover(meta)
  body
}
