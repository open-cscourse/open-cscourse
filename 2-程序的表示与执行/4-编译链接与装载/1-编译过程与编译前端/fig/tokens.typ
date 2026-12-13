// 第 1 步：一行源代码切成记号流。蓝色是记号的类别，灰色是它在源文件里的原文。
// 空白与注释被丢掉，每个记号都带着行列位置。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 3.5), anchor: "west", raw("  return n * fact(n - 1);   # 递归"))
  line((2.4, 3.2), (2.4, 2.75), stroke: 1pt + accent, mark: arrow(accent))
  content((2.6, 3.0), anchor: "west", tiny(text(fill: accent)[一遍扫描，不回溯]))
  let toks = (
    ("keyword", "return"), ("ident", "n"), ("punct", "*"), ("ident", "fact"),
    ("punct", "("), ("ident", "n"), ("punct", "-"), ("int", "1"), ("punct", ")"),
    ("punct", ";"),
  )
  let x = 0.0
  for (k, t) in toks {
    let w = if t.len() > 3 { 1.5 } else { 0.85 }
    rect((x, 1.6), (x + w, 2.6), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(92%))
    content((x + w / 2, 2.35), tiny(text(fill: accent, k)))
    content((x + w / 2, 1.9), raw(t))
    x = x + w + 0.15
  }
  // 三条规则
  content((0, 1.2), anchor: "north-west", small[
    `[0-9]+` → 整数　　`[A-Za-z_][A-Za-z0-9_]*` → 标识符，再查表认出关键字　　`#` 到行尾 → 丢掉])
})
