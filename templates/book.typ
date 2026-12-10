// 全书版式（方案 C）。标题层级：= 篇，== 章，=== 节，==== 小节，===== 主题，====== 小标题。
#import "style.typ": *

#let book(title: "OPEN CSCOURSE", subtitle: "计算机系统导论与智能计算系统", body) = {
  set document(title: title)
  set page(paper: "a4", margin: (inside: 2.4cm, outside: 2cm, top: 2.4cm, bottom: 2.2cm))
  set text(font: serif, size: 10.5pt, lang: "zh", region: "cn", fill: ink)
  set par(justify: true, leading: 0.8em, first-line-indent: (amount: 2em, all: true))
  show raw: set text(font: mono, size: 8.6pt)
  show raw.where(block: true): it => block(width: 100%, fill: rgb("#F4F6F8"), inset: 0.8em, radius: 3pt,
    stroke: (left: 2pt + accent.lighten(40%)), it)
  show strong: set text(font: sans, weight: "medium", fill: accent.darken(25%))
  show: styled-tables
  show table: set text(size: 9pt)
  show figure.caption: set text(size: 9pt, fill: gray.darken(30%))
  show heading: set text(font: sans, fill: ink)
  show heading: set par(first-line-indent: 0pt)

  // 篇：整页
  show heading.where(level: 1): it => if not it.outlined { text(size: 20pt, weight: "bold", it.body); v(1em) } else {
    pagebreak(weak: true)
    page(header: none, fill: accent, {
      set par(first-line-indent: 0pt)
      v(1fr)
      text(size: 34pt, weight: "bold", fill: white, it.body)
      v(2fr)
    })
  }
  // 章：页首色块
  show heading.where(level: 2): it => {
    pagebreak(weak: true)
    block(width: 100%, fill: accent, outset: (left: 2.4cm, right: 2cm, top: 2.4cm), inset: (top: 2.2cm, bottom: 1cm),
      below: 1.5cm, text(size: 28pt, weight: "bold", fill: white, it.body))
  }
  // 节
  show heading.where(level: 3): it => block(above: 2.2em, below: 1em, {
    text(size: 17pt, fill: accent, it.body)
    v(-0.5em)
    line(length: 100%, stroke: 0.8pt + accent.lighten(40%))
  })
  // 小节
  show heading.where(level: 4): it => block(above: 2em, below: 0.9em, text(size: 14pt, it.body))
  show heading.where(level: 5): set text(size: 12pt, fill: accent.darken(20%))
  show heading.where(level: 5): set block(above: 1.6em, below: 0.8em)
  show heading.where(level: 6): set text(size: 10.5pt)

  set page(header: context {
    let p = counter(page).get().first()
    let here-chapters = query(heading.where(level: 2)).filter(x => x.location().page() == p)
    let before = query(heading.where(level: 2).before(here()))
    if before.len() > 0 and here-chapters.len() == 0 {
      set text(size: 8.5pt, fill: gray.darken(20%), font: sans)
      if calc.even(p) [#p #h(1fr) #title] else [#before.last().body #h(1fr) #p]
      v(-0.6em)
      line(length: 100%, stroke: 0.4pt + gray.lighten(30%))
    }
  })

  // 封面
  page(margin: 0pt, header: none, rect(width: 100%, height: 100%, fill: accent, inset: 2.5cm, {
    set par(first-line-indent: 0pt)
    v(5cm)
    text(size: 44pt, weight: "bold", fill: white, font: sans, title)
    v(0.6em)
    text(size: 18pt, fill: white.transparentize(15%), font: sans, subtitle)
    v(1fr)
    line(length: 6cm, stroke: 2pt + white)
    text(size: 11pt, fill: white, font: sans)[开源知识库 · github.com/open-cscourse/open-cscourse]
  }))
  {
    show outline.entry.where(level: 1): it => { v(0.8em); strong(it) }
    outline(depth: 3, indent: 1.5em, title: [目录])
  }
  body
}
