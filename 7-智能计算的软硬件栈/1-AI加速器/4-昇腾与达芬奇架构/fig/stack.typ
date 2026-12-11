// 左边是昇腾软件栈里那条架构无关与架构相关的分界，右边是按开发者水平分开的三层接口。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((3.0, 6.0), strong(small[分界画在图这一级]))
  unit(draw, (0.3, 5.1), (5.7, 5.7), text(size: 5.5pt)[深度学习框架])
  unit(draw, (0.3, 4.2), (5.7, 4.8), text(size: 5.5pt)[图引擎，把整张图切开并安排执行，与架构无关], new: true)
  unit(draw, (0.3, 3.3), (5.7, 3.9), text(size: 5.5pt)[CANN 的算子库、编译器与运行时，与架构相关], new: true)
  unit(draw, (0.3, 2.4), (5.7, 3.0), text(size: 5.5pt)[芯片上的任务调度器], new: true)
  unit(draw, (0.3, 1.5), (5.7, 2.1), text(size: 5.5pt)[若干个达芬奇核], new: true)
  for y in (5.1, 4.2, 3.3, 2.4) {
    line((3.0, y), (3.0, y - 0.3), stroke: 0.8pt + ink, mark: arrow(ink))
  }
  line((0.1, 4.05), (5.75, 4.05), stroke: (dash: "dashed", paint: warn, thickness: 0.7pt))
  content((3.0, 1.1), text(size: 5.5pt)[换一代芯片时，这条线以下重做])
  // 右：三层开发者接口
  content((10.4, 6.0), strong(small[三层接口对应三类开发者]))
  let band(y, who, what, cuda) = {
    content((7.0, y + 0.3), anchor: "east", text(size: 5.5pt, who))
    unit(draw, (7.2, y), (10.9, y + 0.6), text(size: 5.5pt, what), new: true)
    content((11.1, y + 0.3), anchor: "west", text(size: 5pt, cuda))
  }
  band(4.9, [初学者], [算子库与数学模型], [相当于 cuDNN 与 TVM 那一层])
  band(3.7, [熟练的开发者], [核函数与并行编程模型], [相当于 CUDA C 那一层])
  band(2.5, [最懂硬件的人], [体系结构相关的内建函数], [英伟达一侧不公开])
  line((9.05, 4.9), (9.05, 4.3), stroke: 0.8pt + accent, mark: arrow(accent))
  line((9.05, 3.7), (9.05, 3.1), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (7.2, 1.5), (10.9, 2.1), text(size: 5.5pt)[达芬奇指令集], new: true)
  line((9.05, 2.5), (9.05, 2.1), stroke: 0.8pt + accent, mark: arrow(accent))
  content((10.4, 1.1), text(size: 5.5pt)[上面两层写得出来，下面一层才跑得满])
})
