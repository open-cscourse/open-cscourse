// 三种打破“一个内核管一台机器”的办法，以及各自把什么搬到了哪里。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：传统共享内存内核
  content((1.8, 4.3), anchor: "south", small(strong[一个内核，共享的数据结构]))
  for i in range(4) {
    unit(draw, (i * 0.9, 3.3), (i * 0.9 + 0.8, 3.9), tiny[核 #i])
    line((i * 0.9 + 0.4, 3.3), (i * 0.9 + 0.4, 2.9), stroke: 0.7pt + ink)
  }
  unit(draw, (0, 2.1), (3.6, 2.9), align(center, tiny[一份就绪队列、一张页表、一把锁\ 改一个字段就是一次缓存行迁移]))
  content((1.8, 2.0), anchor: "north", box(width: 4.0cm, align(center, tiny[
    每加一个核都要重新找出下一个被争抢的字段])))
  // 中：多核内核
  content((6.6, 4.3), anchor: "south", small(strong[把多核当分布式系统]))
  for i in range(4) {
    unit(draw, (4.8 + i * 0.9, 3.3), (4.8 + i * 0.9 + 0.8, 3.9), tiny[核 #i], new: true)
    unit(draw, (4.8 + i * 0.9, 2.5), (4.8 + i * 0.9 + 0.8, 3.1), tiny[副本], new: true)
    line((4.8 + i * 0.9 + 0.4, 3.3), (4.8 + i * 0.9 + 0.4, 3.1), stroke: 0.7pt + accent)
  }
  for i in range(3) {
    line((5.6 + i * 0.9, 2.8), (5.6 + i * 0.9 + 0.1, 2.8), stroke: 0.8pt + accent, mark: biarrow(accent))
  }
  content((6.6, 2.4), anchor: "north", box(width: 4.0cm, align(center, tiny[
    没有共享的数据结构，状态各存一份副本，改动靠消息传播；
    翻译缓存失效这类全局操作改成一棵按延迟排序的多播树])))
  // 右：旁路
  content((11.4, 4.3), anchor: "south", small(strong[把内核整个旁路掉]))
  unit(draw, (9.6, 3.1), (13.2, 3.9), align(center, tiny[应用 + 用户态驱动\ 自己的网络栈或存储栈]), new: true)
  unit(draw, (9.6, 2.1), (11.3, 2.7), tiny[内核\ 只在建立时参与])
  unit(draw, (11.5, 2.1), (13.2, 2.7), tiny[设备队列\ 直接映射进来], new: true)
  line((12.35, 3.1), (12.35, 2.7), stroke: 1pt + accent, mark: biarrow(accent))
  line((10.45, 3.1), (10.45, 2.7), stroke: (dash: "dashed", paint: ink, thickness: 0.7pt))
  content((11.4, 2.0), anchor: "north", box(width: 4.0cm, align(center, tiny[
    数据路径上一次陷入也没有，代价是设备归这一个应用、忙等烧掉一个核、
    共享与计费都要自己重做])))
  // 第三种：语言代替硬件划界
  unit(draw, (0, 0.1), (13.2, 1.1), align(left, box(width: 12.8cm, small[
    *还有一条是换一种划界的办法*：不用页表，而用语言的类型与所有权规则保证一个部件动不了另一个部件的内存，
    于是全部代码跑在同一个特权级上，跨部件调用退化成一次函数调用。
    #tiny[代价是只有用这门语言写的程序才进得来，受信任的部分从“硬件加内核”变成“编译器、运行时加内核”，
    自动内存管理还要在内核里按时交账。]])), new: true)
})
