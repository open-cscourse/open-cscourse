// 5.2.2 核函数级硬件性能剖析与并发正确性调试双翼方法图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左翼 核函数硬件性能剖析
  rect((0, 0.08), (6.72, 5.95), radius: 0.12, fill: white, stroke: 0.85pt + accent)
  unit(draw, (0.24, 5.10), (6.48, 5.75),
    small(text(fill: accent)[*一、核函数级硬件剖析（定位慢在哪里）*]),
    new: true, w: 0.9pt)

  unit(draw, (0.24, 3.56), (6.48, 4.86),
    align(center)[*宏观峰值吞吐占比（SOL%）与屋顶线对照*\
      #tiny[算力与带宽占比双低代表发射延迟或占用率受限\ 带宽占比高而算力低代表片外访存受限]],
    bg: grey.lighten(45%), c: ink)

  line((3.36, 3.56), (3.36, 3.22), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.24, 1.92), (6.48, 3.20),
    align(center)[*线程束停顿周期归因（Warp Stall Reasons）*\
      #tiny[长记分牌停顿指向等待片外高带宽显存数据返回\ 短记分牌与屏障停顿指向共享内存访问或块内同步]],
    new: true, w: 0.85pt)

  line((3.36, 1.92), (3.36, 1.58), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.24, 0.28), (6.48, 1.56),
    align(center)[*细粒度访存效率与片上资源核查*\
      #tiny[全局访存扇区合并效率（理想字节除以实传扇区字节）\ 共享内存存储体冲突路数与寄存器溢出局部显存流量]],
    bg: grey.lighten(45%), c: ink)

  // 右翼 并发访存卫士与数值异常调试
  rect((7.12, 0.08), (13.84, 5.95), radius: 0.12, fill: white, stroke: 0.85pt + warn)
  unit(draw, (7.36, 5.10), (13.60, 5.75),
    small(text(fill: warn)[*二、并发卫士与数值调试（定位错在哪里）*]),
    bg: warn.lighten(90%), c: warn, w: 0.9pt)

  unit(draw, (7.36, 3.56), (13.60, 4.86),
    align(center)[*非法与越界访存检查（Memcheck）*\
      #tiny[逐指令拦截全局、共享与局部地址越界或未对齐读写\ 精确报告出错指令偏移与所属线程块、线程三维坐标]],
    bg: grey.lighten(45%), c: ink)

  line((10.48, 3.56), (10.48, 3.22), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (7.36, 1.92), (13.60, 3.20),
    align(center)[*共享内存竞争与屏障检查（Racecheck）*\
      #tiny[追踪片上共享内存无屏障保护的读写与写写并发冲突\ 拦截线程束分支发散路径上部分线程漏执行同步屏障]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((10.48, 1.92), (10.48, 1.58), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (7.36, 0.28), (13.60, 1.56),
    align(center)[*语句级非数值异常溯源（`NaN` / `Inf` 定位）*\
      #tiny[编译期织入轻量通道状态归约并关联静态源码映射表\ 锁定首个产生非数值的核内语句、掩码填充与输入边界]],
    bg: grey.lighten(45%), c: ink)
})
