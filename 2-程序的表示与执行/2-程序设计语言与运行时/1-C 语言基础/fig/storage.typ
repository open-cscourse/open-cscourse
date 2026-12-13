// 第 2 步：static 的两种含义。放在函数外面它改链接，放在函数里面它改存储期。
// 图中的符号类别由 ../code/test.py 用 nm 读出来。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let box(x, y, w, h, title, lines) = {
    rect((x, y), (x + w, y + h), stroke: 0.8pt + ink, fill: white)
    content((x + 0.15, y + h - 0.12), anchor: "north-west", mono(title))
    for (k, l) in lines.enumerate() {
      content((x + 0.25, y + h - 0.62 - k * 0.42), anchor: "north-west",
        small(text(fill: l.at(1), l.at(0))))
    }
  }
  box(0, 0.5, 5.3, 3.8, "w2.c", (
    ([#mono("static char word[32];")], ink),
    ([#mono("static void report(void)")], ink),
    ([　　#mono("static int shown;")], accent),
    ([#mono("int main(...)")], ink),
    ([　　#mono("size_t len;")], warn),
    ([　　#mono("wf_count[i]++;")], ink),
  ))
  box(7.3, 0.5, 5.4, 3.8, "w2tab.c", (
    ([#mono("const char *const wf_key[8];")], ink),
    ([#mono("int32_t wf_count[8];")], ink),
    ([#mono("int wf_verbose;")], ink),
    ([#mono("static size_t wf_len[8];")], ink),
    ([#mono("static long probes;")], ink),
    ([#mono("int wf_lookup(...)")], ink),
  ))
  // 看得见的与看不见的
  line((5.4, 2.52), (7.2, 2.52), stroke: 0.9pt + accent, mark: arrow(accent))
  content((6.3, 2.6), anchor: "south", small(text(fill: accent)[看得见]))
  line((7.2, 1.45), (5.4, 1.45), stroke: (paint: warn, thickness: 0.9pt, dash: "dashed"))
  content((6.3, 1.22), anchor: "north", small(text(fill: warn)[看不见]))
  line((6.1, 1.3), (6.5, 1.6), stroke: 1pt + warn)
  line((6.1, 1.6), (6.5, 1.3), stroke: 1pt + warn)

  content((0, 0.3), anchor: "north-west", small(text(fill: accent)[
    外部链接的名字别的源文件也用得上，#mono("nm") 把它们列成大写的 #mono("T") 和 #mono("B")；]))
  content((0, -0.1), anchor: "north-west", small(text(fill: warn)[
    加了 #mono("static") 的名字只在本文件内可见，列成小写的 #mono("t") 和 #mono("b")。]))
  content((0, -0.5), anchor: "north-west", small[
    函数里的 #mono("static int shown") 同样不在栈上，#mono("nm") 把它列成 #mono(".bss") 里的 #mono("shown.0")，
    只有 #mono("size_t len") 是自动存储期的。])
})
