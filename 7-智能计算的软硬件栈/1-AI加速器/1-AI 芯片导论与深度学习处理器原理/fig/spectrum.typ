// 四条技术路线在灵活性与能效上的位置。纵轴是相对于通用处理器的能效倍数，只取数量级，
// 具体倍数随负载、工艺与基线的选法变化很大。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let X(f) = f * 2.1
  let Y(e) = calc.log(e) * 1.5
  for e in (1, 10, 100, 1000) {
    line((0, Y(e)), (X(4.6), Y(e)), stroke: 0.3pt + luma(222))
    content((-0.2, Y(e)), small[#e 倍], anchor: "east")
  }
  line((0, 0), (X(4.6), 0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((0, 0), (0, Y(2000)), stroke: 0.9pt + ink, mark: arrow(ink))
  content((X(2.3), -1.5), small[灵活性（能支持多宽的负载）], anchor: "north")
  content((-1.1, Y(2000)), small[能效（相对通用处理器的倍数，对数坐标）], anchor: "south")
  let pts = (
    (0.45, 700, [专用集成电路 ASIC], [功能固定，流片后改不了]),
    (1.3, 150, [领域专用架构 DSA], [只做一类计算，如 TPU、NPU]),
    (2.2, 40, [现场可编程门阵列 FPGA], [改写配置即可，开发用硬件描述语言]),
    (3.1, 10, [图形处理器 GPU], [大量弱核，靠数据并行]),
    (4.0, 1, [通用处理器 CPU], [任何程序都能跑]),
  )
  for (f, e, name, note) in pts {
    circle((X(f), Y(e)), radius: 0.13, fill: accent, stroke: none)
    content((X(f) + 0.2, Y(e) + 0.1), anchor: "west", small(name))
    content((X(f) + 0.2, Y(e) - 0.28), anchor: "west", text(size: 6pt, fill: luma(90), note))
  }
  for (f, t) in ((0.45, [低]), (4.0, [高])) {
    content((X(f), -0.42), small(t), anchor: "north")
  }
  // 改一次设计要等多久：注记里点出是哪条路线，不靠横向位置去对应
  content((X(0.3), -1.02), anchor: "west", small[
    改一次要等多久：ASIC 的掩模以月计，FPGA 的比特流以天计，CPU 的可执行文件以分钟计])
})
