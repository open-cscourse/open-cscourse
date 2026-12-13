// 第 2 步与第 3 步：同一组分配序列、同一台机器上各种策略实测的峰值利用率与吞吐。
// 数值出自 ../code/ 下的 a0 到 a3，吞吐取七次运行的中位数。蓝色是第 3 步的分离适配。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let x1 = 3.9      // 利用率那组柱子的起点
  let w1 = 3.3      // 利用率为 1 时的长度
  let x2 = 8.0      // 吞吐那组柱子的起点
  let w2 = 3.6      // 每秒 13 兆次操作对应的长度
  let rows = (
    ([第 0 步　只往前推], 0.092, 8.8, "0.092", "8.8", false),
    ([第 1 步　隐式链表，首次适配], 0.816, 0.12, "0.816", "0.12", false),
    ([显式链表，首次适配，后进先出], 0.521, 7.5, "0.521", "7.5", false),
    ([　同上，改为先进先出], 0.726, 8.9, "0.726", "8.9", false),
    ([　同上，改为地址有序插入], 0.816, 0.93, "0.816", "0.93", false),
    ([　同上，改为最佳适配], 0.843, 4.0, "0.843", "4.0", false),
    ([显式链表，首次适配，延迟合并], 0.399, 2.2, "0.399", "2.2", false),
    ([　同上，改为最佳适配], 0.818, 1.8, "0.818", "1.8", false),
    ([第 3 步　分离适配，桶内多看四个], 0.843, 11.9, "0.843", "11.9", true),
  )
  let n = rows.len()
  let h = 0.42
  for (i, r) in rows.enumerate() {
    let (name, util, tput, ulab, tlab, hot) = r
    let y = (n - 1 - i) * h
    let c = if hot { accent } else { ink }
    content((x1 - 0.2, y + h / 2), anchor: "east", tiny(text(fill: c, name)))
    rect((x1, y + 0.06), (x1 + util * w1, y + h - 0.06), stroke: none, fill: c.lighten(40%))
    content((x1 + util * w1 + 0.1, y + h / 2), anchor: "west", tiny(text(fill: c, ulab)))
    rect((x2, y + 0.06), (x2 + tput / 13 * w2, y + h - 0.06), stroke: none,
      fill: c.lighten(70%))
    content((x2 + tput / 13 * w2 + 0.1, y + h / 2), anchor: "west", tiny(text(fill: c, tlab)))
  }
  line((x1, 0), (x1, n * h), stroke: 0.7pt + ink)
  line((x2, 0), (x2, n * h), stroke: 0.7pt + ink)
  content((x1, n * h + 0.1), anchor: "south-west", tiny[峰值利用率])
  content((x2, n * h + 0.1), anchor: "south-west", tiny[吞吐，每秒百万次操作])
})
