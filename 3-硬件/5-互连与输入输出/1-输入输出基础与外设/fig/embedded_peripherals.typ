// 3.5.1 典型嵌入式通用外设（GPIO、UART 与硬件定时器 PWM）微结构原理图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏：GPIO 引脚结构与消抖 (0 .. 4.52)
  rect((0, 0.10), (4.52, 6.65), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((2.26, 6.32), anchor: "center", [*通用输入输出引脚 GPIO*])

  unit(draw, (0.22, 4.76), (4.30, 5.96),
    [*方向与输出寄存器*\ #tiny[`DIR` 控推挽三态门使能\ `OUT` 置位或清除引脚电平]],
    new: true)

  unit(draw, (0.22, 3.34), (4.30, 4.54),
    [*上拉与下拉电阻网络*\ #tiny[按键断开时锚定确定电平\ 开漏输出支持多设备线与]],
    bg: white, c: ink)

  unit(draw, (0.22, 1.84), (4.30, 3.12),
    [*施密特触发器与消抖*\ #tiny[簧片闭合伴随毫秒级弹跳\ 迟滞阈值加定时采样滤毛刺]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (0.22, 0.30), (4.30, 1.60),
    [*引脚复用器 Pin Mux*\ #tiny[在通用引脚与串口、定时器\ 等片上外设通道间切换连接]],
    bg: okcol.lighten(90%), c: okcol)

  // 中栏：UART 异步帧格式与 16 倍过采样 (4.74 .. 9.48)
  rect((4.74, 0.10), (9.48, 6.65), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((7.11, 6.32), anchor: "center", [*通用异步收发器 UART*])

  // UART 帧波形框
  rect((4.94, 3.68), (9.28, 5.96), radius: 0.08, fill: white, stroke: 0.7pt + ink.lighten(35%))
  content((7.11, 5.66), anchor: "center", tiny[*无随路时钟异步串行帧（低位先行）*])

  line((5.10, 5.05), (5.55, 5.05), (5.55, 4.22), (6.15, 4.22), stroke: 1.05pt + warn)
  line((6.15, 4.22), (6.15, 5.05), (7.65, 5.05), stroke: 1.05pt + accent)
  line((6.15, 4.22), (7.65, 4.22), stroke: 1.05pt + accent)
  line((7.65, 4.22), (7.65, 5.05), (8.25, 5.05), (8.25, 4.22), (7.65, 4.22), stroke: 0.9pt + okcol)
  line((8.25, 5.05), (9.12, 5.05), stroke: 1.05pt + ink)

  content((5.32, 5.26), anchor: "center", tiny[空闲])
  content((5.85, 3.96), anchor: "center", tiny(text(fill: warn)[起始 `0`]))
  content((6.90, 4.64), anchor: "center", tiny(text(fill: accent)[`D0..D7`]))
  content((7.95, 4.64), anchor: "center", tiny(text(fill: okcol)[校验]))
  content((8.68, 5.26), anchor: "center", tiny[停止 `1`])

  unit(draw, (4.94, 2.02), (9.28, 3.42),
    [*波特率分频与 `16` 倍过采样*\ #tiny[见下降沿计 `8` 拍确认起始中心\ 此后每 `16` 拍在码元正中采样]],
    new: true)

  unit(draw, (4.94, 0.30), (9.28, 1.76),
    [*收发硬件 `FIFO` 与超时中断*\ #tiny[达水位线触发单次批量搬运中断\ 接收超时兜底冲刷尾部零散字节]],
    bg: okcol.lighten(90%), c: okcol)

  // 右栏：硬件定时器、看门狗与 PWM 脉宽调制 (9.70 .. 14.20)
  rect((9.70, 0.10), (W, 6.65), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((11.95, 6.32), anchor: "center", [*硬件定时器与脉宽调制*])

  unit(draw, (9.92, 4.62), (13.98, 5.96),
    [*预分频与自动重装载*\ #tiny[主时钟经 `PSC` 分频驱动 `CNT`\ 达 `ARR` 归零并报周期溢出中断]],
    new: true)

  // PWM 锯齿波与占空比框
  rect((9.92, 2.02), (13.98, 4.38), radius: 0.08, fill: white, stroke: 0.7pt + ink.lighten(35%))
  content((11.95, 4.10), anchor: "center", tiny[*比较寄存器 `CCR` 生成 `PWM`*])
  line((10.18, 2.95), (11.85, 3.72), (11.85, 2.95), (13.52, 3.72), (13.52, 2.95), stroke: 0.95pt + accent)
  line((10.15, 3.38), (13.75, 3.38), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"))
  content((13.72, 3.58), anchor: "east", tiny(text(fill: warn)[`CCR`]))
  line((10.18, 2.58), (11.11, 2.58), (11.11, 2.18), (11.85, 2.18), (11.85, 2.58), (12.78, 2.58), (12.78, 2.18), (13.52, 2.18), stroke: 1.05pt + okcol)
  content((11.95, 2.74), anchor: "center", tiny(text(fill: okcol)[占空比 `CCR / ARR`]))

  unit(draw, (9.92, 0.30), (13.98, 1.76),
    [*看门狗定时器 Watchdog*\ #tiny[独立低频时钟倒计时，死锁逾期\ 未“喂狗”清零即触发全芯片复位]],
    bg: warn.lighten(92%), c: warn)
})
