// 4.2.5 内核网络栈与数据中心网络开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*本节核心追问*\
      #small[百吉比特线速与微秒级机房交互下，如何突破内核协议栈与浅缓冲交换瓶颈实现零拷贝低延迟通信]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、内核收包通路], [*NAPI 轮询与周期墙*],
      [DMA 环与中断转轮询 \ RSS 分核与分段卸载 \ 线速小包 CPU 周期墙]),
    (1 * (bw + gap), [二、旁路与快路径], [*DPDK 与 eBPF/XDP*],
      [VFIO 大页与绑核轮询 \ 无锁环单核千万级转发 \ XDP 早钩子与内核协同]),
    (2 * (bw + gap), [三、机房交换网络], [*Clos 胖树与 DCTCP*],
      [脊叶胖树无阻塞全对分 \ 大象流碰撞与自适应路 \ Incast 崩溃与比例缩窗]),
    (3 * (bw + gap), [四、远程直接访存], [*RDMA 与无损以太网*],
      [智能网卡卸载传输协议 \ 内存钉住与单双边语义 \ RoCEv2 流控与拥塞协同]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([绕开\ 内核], [跨机\ 互连], [硬件\ 卸载])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑分布式存储与智算集群])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承上启下的高性能网络底座*\
      #small[向下衔接中断、DMA 与互连拓扑（3.5）及套接字多路复用（4.2.2–4.2.3），向上支撑分布式系统（4.3）与大模型训练推理（8.1–8.2）]],
    new: false, w: 0.85pt)
})
