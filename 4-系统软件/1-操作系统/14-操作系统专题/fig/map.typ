// 六个专题各要改掉通用内核的哪一条假设。左列是假设，右列是改法与它要付的账。
#import "common.typ": *
#show: base
#let rows = (
  ("调度只要平均公平就行", "实时与嵌入式：要最坏情况的上界", "把不确定的东西整个去掉，通用性随之丢掉"),
  ("进程隔离就够了", "Android：每应用一个标识加一道权限", "框架自己成了一个必须可信的庞然大物"),
  ("要扩展内核就得改内核", "内核扩展与观测：装一段受限的程序", "能表达的东西受限，验证器自己也会错"),
  ("内核该提供抽象", "微内核、外核与能力：抽象交给库", "每道边界上千周期，兼容性要另外补"),
  ("一个内核管一台机器", "新型内核结构：复制、消息、旁路", "共享与公平要应用自己重做一遍"),
  ("地址翻译的代价可以忽略", "虚拟内存研究：换页表、换粒度、换位置", "粒度一粗，按页记账的那些本事就没了"),
)
#canvas(length: 1cm, {
  import draw: *
  let y0 = 0
  for (i, r) in rows.enumerate() {
    let y = y0 - i * 0.95
    unit(draw, (0, y - 0.72), (4.5, y), small(r.at(0)), col: warn,
      bg: warn.lighten(92%))
    line((4.5, y - 0.36), (5.2, y - 0.36), stroke: 0.9pt + accent, mark: arrow(accent))
    unit(draw, (5.2, y - 0.72), (10.2, y), small(r.at(1)), new: true)
    content((10.5, y - 0.36), anchor: "west", tiny(text(fill: ink.lighten(20%), r.at(2))))
  }
  content((0, 0.45), anchor: "west", small[被改掉的假设])
  content((5.2, 0.45), anchor: "west", small(text(fill: accent)[改法]))
  content((10.5, 0.45), anchor: "west", small[代价])
})
