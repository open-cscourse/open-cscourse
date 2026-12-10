// 幻灯片版式（方案 C）：touying 的 metropolis 主题，配色和字体与书一致。
// 标题层级：= 小节（分隔页），== 一张幻灯片。
#import "@preview/touying:0.8.0": *
#import themes.metropolis: *
#import "style.typ": *

#let deck(title: none, subtitle: none, body) = {
  show: metropolis-theme.with(aspect-ratio: "16-9",
    config-colors(primary: accent, primary-light: accent.lighten(60%), secondary: ink,
      neutral-lightest: white, neutral-dark: ink, neutral-darkest: ink),
    config-info(title: title, subtitle: subtitle, author: [OPEN CSCOURSE], date: none,
      institution: [计算机系统导论 · 智能计算系统]))
  set text(font: sans, size: 20pt, lang: "zh", region: "cn")
  show raw: set text(font: mono)
  show strong: set text(fill: accent)
  show: styled-tables
  show table: set text(size: 16pt)
  title-slide()
  body
}
