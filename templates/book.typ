// 全书版式（方案 C）。标题层级：= 篇，== 章，=== 节，==== 小节，===== 主题，====== 小标题。
#import "style.typ": *

// 把标题之类的内容转成纯文本
#let plain(c) = if type(c) == str { c } else if c.has("text") { c.text } else if c.has("children") {
  c.children.map(plain).join("") } else if c.has("body") { plain(c.body) } else if c == [ ] { " " } else { "" }

// 正文里的节、小节标题：把目录用的“2.1　名”“2.1.1　名”改写成“第 1 节　名”“第 1 小节　名”
#let renumber(body, unit) = {
  let t = plain(body)
  let k = t.position("　")
  if k == none { return body }
  let n = t.slice(0, k).split(".").last()
  [第 #n #unit　#t.slice(k + "　".len())]
}
#let sec-title(body) = renumber(body, "节")
#let sub-title(body) = renumber(body, "小节")
#let hcount = counter("oc-heading")

#let book(title: "OPEN CSCOURSE", subtitle: "计算机系统导论与智能计算系统", title-size: 44pt, body) = {
  set document(title: title)
  set page(paper: "a4", margin: (inside: 2.4cm, outside: 2cm, top: 2.4cm, bottom: 2.2cm))
  set text(font: serif, size: 10.5pt, lang: "zh", region: "cn", fill: ink)
  set par(justify: true, leading: 0.8em, first-line-indent: (amount: 2em, all: true))
  show raw: set text(font: mono, size: 8.6pt, ligatures: false, features: (calt: 0))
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
  // 章：页首色块，下面是本章目录（目录里的节和小节保留 2.1、2.1.1 这样的编号）。
  // 色块按奇偶页的内外边距出血到纸边；目录相对纸面左右居中。
  show heading.where(level: 2): it => {
    pagebreak(weak: true)
    context {
      let odd = calc.odd(here().page())
      let (l, r) = if odd { (2.4cm, 2cm) } else { (2cm, 2.4cm) }
      block(width: 100%, fill: accent, outset: (left: l, right: r, top: 2.4cm), inset: (top: 2.2cm, bottom: 1cm),
        below: 2.2cm, text(size: 28pt, weight: "bold", fill: white, it.body))
      let later = query(heading.where(level: 1).or(heading.where(level: 2)).after(it.location()))
        .filter(h => h.location() != it.location())
      let sel = heading.where(level: 3).or(heading.where(level: 4)).after(it.location())
      if later.len() > 0 { sel = sel.before(later.first().location()) }
      set par(first-line-indent: 0pt)
      set text(font: sans, size: 10.5pt, fill: ink)
      show outline.entry.where(level: 3): e => { v(0.8em, weak: true); text(weight: "medium", e) }
      show outline.entry.where(level: 4): set text(weight: "regular")
      move(dx: (r - l) / 2, align(center, block(width: 82%, align(left,
        outline(title: none, target: sel, indent: 1.5em)))))
      v(1.6cm)   // 简明版的章开场白排在本章目录下面，留出距离
    }
  }
  // 节：另起一页，这一页不排页眉，标题上移到页眉的位置
  show heading.where(level: 3): it => {
    pagebreak(weak: true)
    hcount.update(())   // 简明版的节下面直接是各部分，没有小节，也要在这里清零
    v(-1.0cm)
    block(above: 0em, below: 1.2em, {
      text(size: 17pt, weight: "medium", fill: accent, sec-title(it.body))
      v(-0.5em)
      line(length: 100%, stroke: 0.8pt + accent.lighten(40%))
    })
  }
  // 小节：正文里写成“第 1 小节　名”，并把小节内的标题计数清零
  show heading.where(level: 4): it => {
    hcount.update(())
    block(above: 2.2em, below: 1em, text(size: 14pt, weight: "bold", fill: accent, sub-title(it.body)))
  }
  // 小节内的各级标题：编号 1.、1.1.、1.1.1.……，颜色由深到浅都用主题色
  show heading: it => if it.level < 5 { it } else {
    let k = it.level - 4
    hcount.step(level: k)
    let size = if k == 1 { 12pt } else if k == 2 { 11pt } else { 10.5pt }
    block(above: if k == 1 { 1.8em } else { 1.4em }, below: 0.7em,
      text(size: size, weight: "bold", fill: if k == 1 { accent.darken(15%) } else { accent.darken(35%) },
        context { hcount.display((..n) => n.pos().slice(0, k).map(str).join(".") + ".") } + h(0.6em) + it.body))
  }

  // 页眉：页码在外侧，另一侧写当前的章和节；章首页和节首页不排页眉
  set page(header: context {
    let p = counter(page).get().first()
    let phys = here().page()
    let upto(level) = query(heading.where(level: level)).filter(x => x.location().page() <= phys)
    let chs = upto(2)
    let secs = upto(3)
    let starts-here(hs) = hs.len() > 0 and hs.last().location().page() == phys
    if chs.len() > 0 and not starts-here(chs) and not starts-here(secs) {
      let ch = chs.last()
      let secs = secs.filter(x => x.location().page() >= ch.location().page())
      let label = if secs.len() > 0 [#ch.body　#sec-title(secs.last().body)] else [#ch.body]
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
  let repo = sys.inputs.at("repo", default: "github.com/open-cscourse/open-cscourse")
  let ver = sys.inputs.at("version", default: none)
  let dt = sys.inputs.at("date", default: none)
  page(margin: 0pt, header: none, rect(width: 100%, height: 100%, fill: accent, inset: 2.5cm, {
    set par(first-line-indent: 0pt)
    v(5cm)
    text(size: title-size, weight: "bold", fill: white, font: sans, title)
    v(0.6em)
    text(size: 18pt, fill: white.transparentize(15%), font: sans, subtitle)
    v(1fr)
    line(length: 6cm, stroke: 2pt + white)
    text(size: 11pt, fill: white, font: sans)[开源知识库　#repo]
    if ver != none or dt != none {
      v(0.35em)
      text(size: 9.5pt, fill: white.transparentize(20%), font: sans)[#if ver != none [版本 #ver]#if ver != none and dt != none [　]#if dt != none [#dt]]
    }
  }))
  {
    show outline.entry.where(level: 1): it => { v(0.8em); strong(it) }
    outline(depth: 4, indent: 1.5em, title: [目录])
  }
  body
}
