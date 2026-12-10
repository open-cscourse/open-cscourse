// 全书版式（方案 C）。标题层级：= 篇，== 章，=== 节，==== 小节，===== 主题，====== 小标题。
#import "style.typ": *

// 把标题之类的内容转成纯文本
#let plain(c) = if type(c) == str { c } else if c.has("text") { c.text } else if c.has("children") {
  c.children.map(plain).join("") } else if c.has("body") { plain(c.body) } else if c == [ ] { " " } else { "" }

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
  show figure.caption: set text(size: 9pt)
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
  // 章：页首色块，下面是本章目录；色块按奇偶页的内外边距出血到纸边
  show heading.where(level: 2): it => {
    pagebreak(weak: true)
    context {
      let odd = calc.odd(here().page())
      let (l, r) = if odd { (2.4cm, 2cm) } else { (2cm, 2.4cm) }
      block(width: 100%, fill: accent, outset: (left: l, right: r, top: 2.4cm), inset: (top: 2.2cm, bottom: 1cm),
        below: 1.2cm, text(size: 28pt, weight: "bold", fill: white, it.body))
      // 本章目录：本章内的节和小节
      let later = query(heading.where(level: 1).or(heading.where(level: 2)).after(it.location()))
        .filter(h => h.location() != it.location())
      let sel = heading.where(level: 3).or(heading.where(level: 4)).after(it.location())
      if later.len() > 0 { sel = sel.before(later.first().location()) }
      set par(first-line-indent: 0pt)
      set text(font: sans, size: 10.5pt)
      show outline.entry.where(level: 3): e => { v(0.7em, weak: true); text(weight: "medium", fill: accent, e) }
      show outline.entry.where(level: 4): set text(weight: "regular", fill: ink)
      outline(title: none, target: sel, indent: 1.5em)
    }
  }
  // 节：另起一页
  show heading.where(level: 3): it => {
    pagebreak(weak: true)
    block(above: 0em, below: 1em, {
      text(size: 17pt, fill: accent, it.body)
      v(-0.5em)
      line(length: 100%, stroke: 0.8pt + accent.lighten(40%))
    })
  }
  // 小节：编号用主题色，标题用正文色
  show heading.where(level: 4): it => block(above: 2.2em, below: 1em, {
    let t = plain(it.body)
    let k = t.position("　")
    set text(size: 14pt, weight: "bold")
    if k == none { it.body } else { text(fill: accent, t.slice(0, k)); h(0.7em); t.slice(k + "　".len()) }
  })
  // 主题：主题色加深；小标题：正文色
  show heading.where(level: 5): set text(size: 12pt, weight: "bold", fill: accent.darken(25%))
  show heading.where(level: 5): set block(above: 1.8em, below: 0.8em)
  show heading.where(level: 6): set text(size: 10.5pt, weight: "bold", fill: ink)
  show heading.where(level: 6): set block(above: 1.4em, below: 0.6em)

  // 页眉：页码在外侧，另一侧写当前的章和节（节都从新页开始，所以本页起始的节就是当前节）
  set page(header: context {
    let p = counter(page).get().first()
    let phys = here().page()
    let upto(level) = query(heading.where(level: level)).filter(x => x.location().page() <= phys)
    let chs = upto(2)
    let on-chapter-page = chs.len() > 0 and chs.last().location().page() == phys
    if chs.len() > 0 and not on-chapter-page {
      let ch = chs.last()
      let secs = upto(3).filter(x => x.location().page() >= ch.location().page())
      let label = if secs.len() > 0 [#ch.body　#secs.last().body] else [#ch.body]
      set text(size: 8.5pt, font: sans)
      set par(first-line-indent: 0pt, justify: false)
      block(width: 100%, below: 0.35em, if calc.even(p) {
        grid(columns: (auto, 1fr), align(left, str(p)), align(right, label))
      } else {
        grid(columns: (1fr, auto), align(left, label), align(right, str(p)))
      })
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
    text(size: 11pt, fill: white, font: sans)[开源知识库　github.com/open-cscourse/open-cscourse]
  }))
  {
    show outline.entry.where(level: 1): it => { v(0.8em); strong(it) }
    outline(depth: 4, indent: 1.5em, title: [目录])
  }
  body
}
