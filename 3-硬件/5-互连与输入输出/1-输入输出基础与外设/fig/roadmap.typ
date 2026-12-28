// 3.5.1 输入输出基础与外设开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*输入输出子系统的核心矛盾与设计追问*\
      #small[纳秒级同步处理器如何借助统一编址寄存器、异步中断仲裁与硬件缓冲协同跨越九个数量级速率的异构外设]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、编址与寄存器语义], [*设备控制器与 MMIO*],
      [九个数量级速率跨度 \ 控制状态与数据缓冲 \ 不可缓存强序与栅栏]),
    (1 * (bw + gap), [二、同步与中断仲裁], [*轮询中断与 PLIC*],
      [忙等空转与轮询反转 \ 异步现场保护与触发 \ 优先级阈值与原子认领]),
    (2 * (bw + gap), [三、嵌入式通用外设], [*引脚串口与定时脉宽*],
      [方向上下拉与输入消抖 \ 异步串口帧与过采样 \ 定时器预分频与脉宽]),
    (3 * (bw + gap), [四、人机交互数据通路], [*键盘显示与数字音频*],
      [按键通断码与事件队列 \ 光栅帧缓冲与垂直同步 \ 脉冲编码调制与防断音]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([事件\ 通知], [控制\ 接口], [交互\ 缓冲])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[衔接后续互连与驱动])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*向上承接处理器异常流水线与地址转换，向下引出直接内存访问与系统软件驱动*\
      #small[承接第 3.2 节精确异常与第 3.3 节页表属性，并为第 3.5.2 节直接内存访问及第 4.1 节设备驱动奠定硬件基础]],
    new: false, w: 0.85pt)
})
