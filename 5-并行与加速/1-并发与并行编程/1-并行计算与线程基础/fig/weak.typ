// 第 3 步的另一种测法：问题规模随线程数一起放大，串行段不变。
// 每一条带子按一条执行流手里的样本数画（不是时间），右边的秒数是实测的运行时间，
// 数字由 ../code/p3.c 的 weak 模式测得（串行段占一半的那一组）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let u = 0.042                                 // 每一百万个样本多宽
  let band(y, ser, par, lab, t) = {
    rect((0, y), (ser * u, y + 0.4), fill: warn.lighten(80%), stroke: 0.4pt + ink)
    content((ser * u / 2, y + 0.2), tiny[串行段])
    rect((ser * u, y), ((ser + par) * u, y + 0.4), fill: accent.lighten(80%),
      stroke: 0.4pt + ink)
    if par > 20 { content((ser * u + par * u / 2, y + 0.2), tiny[并行段]) }
    content(((ser + par) * u + 0.15, y + 0.2), anchor: "west", tiny[#t])
    content((-0.15, y + 0.2), anchor: "east", tiny[#lab])
  }
  content((-1.5, 3.95), anchor: "west", small[固定规模：总量钉死在 1 亿个样本。带子的长度是一条执行流手里的样本数])
  band(3.4, 50, 50, [一条线程], [0.500 秒，总量 1 亿])
  band(2.85, 50, 12.5, [四条线程], [0.366 秒，总量 1 亿，加速比 1.36])
  content((-1.5, 2.35), anchor: "west", small[放大规模：每条线程手里的样本数钉死，总量随线程数一起长])
  band(1.8, 50, 50, [一条线程], [0.500 秒，总量 1 亿])
  band(1.25, 50, 50, [四条线程], [0.735 秒，总量 2.5 亿，加速比 1.70])
  content((-1.5, 0.9), anchor: "north-west", box(width: 12.5cm, small[
    串行段两种测法下都是 5 千万个样本。固定规模时并行段被越切越小，串行段在总时间里的份额
    越来越大，加速比到 1.36 为止；放大规模时它的份额一直是 50%，所以加速比能接着往上走。
    两条线程那一组最能说明问题：问题大了一半，运行时间却从 0.500 秒只涨到 0.504 秒——
    古斯塔夫森说不变的量是运行时间而不是问题规模，指的就是这件事。再往上这台机器撑不住，
    四条线程时运行时间涨到 0.735 秒，因为后两条线程背后没有新的物理核。]))
})
