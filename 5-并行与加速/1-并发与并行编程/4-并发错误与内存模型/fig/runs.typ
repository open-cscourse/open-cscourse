// 第 0 步：同样的输入跑一百次，余额之和出现过多少个不同的值，又有多少次恰好是对的。
// 五种配置的数字取自 ../code/b0.c 的五次运行的中位数。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let rows = (
    ([一条线程，每条 20000 笔], 1, 100),
    ([两条线程，每条 100 笔], 1, 100),
    ([两条线程，每条 20000 笔], 37, 23),
    ([四条线程，每条 20000 笔], 88, 6),
    ([四条线程，另加一行日志], 84, 0),
  )
  let y0 = 4.4
  let w = 3.0
  content((4.3, y0 + 0.8), anchor: "south", small[一百次试验里出现过的不同结果数])
  content((8.4, y0 + 0.8), anchor: "south", small[结果恰好正确的试验数])
  for (x0, hi) in ((2.8, 100), (6.9, 100)) {
    line((x0, y0 + 0.55), (x0 + w, y0 + 0.55), stroke: 0.6pt + luma(150))
    for i in range(3) {
      let x = x0 + i * w / 2
      line((x, y0 + 0.49), (x, y0 + 0.55), stroke: 0.6pt + luma(150))
      content((x, y0 + 0.6), anchor: "south", tiny[#calc.round(hi / 2 * i)])
    }
  }
  for (i, r) in rows.enumerate() {
    let (name, distinct, correct) = r
    let y = y0 - i * 0.78
    content((2.65, y), anchor: "east", small(name))
    bar(draw, 2.8, y - 0.17, distinct / 100 * w, 0.34,
      if distinct > 1 { warn } else { good }, [#distinct])
    bar(draw, 6.9, y - 0.17, correct / 100 * w, 0.34,
      if correct > 50 { good } else { warn }, [#correct])
  }
  content((0.0, y0 - 5 * 0.78 - 0.1), anchor: "north-west", small[
    一条线程时结果唯一，次数压到一百笔时一百次试验也全对，压力测试在这里\
    什么也发现不了；线程和次数一加上去，同样的输入几乎每次都给出一个新的答案。])
})
