// 3.5.1 人机交互外设（键盘扫描、光栅帧缓冲双缓冲垂直同步与 PCM 环形音频缓冲）数据通路图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 上半部左：键盘扫描码通路 (0 .. 4.42, 3.32 .. 6.70)
  rect((0, 3.32), (4.42, 6.70), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((2.21, 6.38), anchor: "center", [*键盘矩阵扫描与通断码*])

  unit(draw, (0.20, 4.96), (4.22, 6.08),
    [*行列矩阵与硬件去抖*\ #tiny[逐行扫描检测按键闭合交点\ 生成通码 Make 与断码 Break]],
    new: true)

  line((2.21, 4.96), (2.21, 4.64), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.20, 3.48), (4.22, 4.64),
    [*事件队列与键码映射*\ #tiny[中断入队原始扫描码，结合\ 修饰键译为字符或快捷键事件]],
    bg: white, c: ink)

  // 上半部右：帧缓冲光栅扫描、单缓冲撕裂与双缓冲 VSync (4.64 .. 14.20, 3.32 .. 6.70)
  rect((4.64, 3.32), (W, 6.70), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((9.42, 6.38), anchor: "center", [*光栅帧缓冲显示、单缓冲画面撕裂与双缓冲垂直同步*])

  unit(draw, (4.84, 3.48), (8.00, 6.08),
    [*主存帧缓冲*\ #tiny[每像素 `32 bpp` 排布\ 行步长按缓存行对齐\ 按像素时钟逐行扫描\ 含水平与垂直消隐期]],
    new: true)

  line((8.00, 5.42), (8.42, 5.42), stroke: 0.8pt + warn, mark: arrow(warn))
  line((8.00, 4.10), (8.42, 4.10), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (8.42, 4.86), (13.98, 6.08),
    [*单缓冲引发画面撕裂（Tearing）*\ #tiny[扫描至屏幕中部时新帧覆盖旧帧\ 上半屏旧帧与下半屏新帧错位拼接]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (8.42, 3.48), (13.98, 4.70),
    [*双缓冲加垂直同步（VSync）*\ #tiny[后台缓冲离屏绘制，前台缓冲送显\ 仅在垂直消隐期原子翻转基址指针]],
    bg: okcol.lighten(90%), c: okcol)

  // 下半部：数字音频 PCM 采样量化与乒乓双缓冲防断音 (0 .. 14.20, 0.10 .. 3.10)
  rect((0, 0.10), (W, 3.10), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((7.10, 2.78), anchor: "center", [*数字音频脉冲编码调制（PCM）与环形半满水位中断防断音通路*])

  unit(draw, (0.22, 0.30), (3.85, 2.45),
    [*采样与线性量化*\ #tiny[`48 kHz` 覆盖听觉上限\ `16 bit` 立体声 `192 kB/s`\ 每增 `1 bit` 信噪比升 `6 dB`]],
    new: true)

  line((3.85, 1.38), (4.25, 1.38), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (4.25, 0.30), (10.15, 2.45),
    [*环形乒乓双缓冲（Buffer A | Buffer B）*\ #tiny[按采样时钟匀速读前半区时，发半满中断填后半区\ 读入后半区发全满中断回填前半区\ 处理器逾期未回填即引发爆音断音]],
    bg: okcol.lighten(90%), c: okcol)

  line((10.15, 1.38), (10.55, 1.38), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (10.55, 0.30), (13.98, 2.45),
    [*音频总线与数模转换*\ #tiny[`I2S` 同步时钟传送样点\ `DAC` 与低通滤波还原\ 连续声波驱动扬声器]],
    bg: white, c: ink)
})
