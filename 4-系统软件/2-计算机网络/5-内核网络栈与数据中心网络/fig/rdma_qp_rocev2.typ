// RDMA 内存注册与队列对架构、单双边语义对比及 RoCEv2 PFC + DCQCN 无损协同图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左栏 RDMA 架构（PD/MR/QP）与单边/双边通信语义
  rect((0, 0.10), (7.05, 6.45), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(95%))
  content((3.52, 6.12), anchor: "center", text(fill: accent)[*RDMA 硬件卸载架构与单双边语义*])

  unit(draw, (0.25, 4.18), (3.30, 5.75),
    tiny[*源端用户态进程*\ 已钉住内存区 `MR`\ 本地密钥 `lkey`\ 队列对 `SQ` / `RQ` + `CQ`\ 写 WQE 敲门铃零陷入],
    bg: white, c: accent, w: 0.82pt)

  unit(draw, (3.75, 4.18), (6.80, 5.75),
    tiny[*远端用户态进程*\ 已钉住内存区 `MR`\ 授权远程密钥 `rkey`\ *单边读写时远端 CPU*\ *全程零参与零感知*],
    bg: white, c: ink, w: 0.82pt)

  line((1.77, 4.15), (1.77, 3.55), stroke: 0.88pt + accent, mark: arrow(accent))
  content((1.90, 3.85), anchor: "west", tiny(text(fill: accent)[DMA 取 WQE]))

  line((5.27, 3.55), (5.27, 4.15), stroke: 0.95pt + warn, mark: arrow(warn))
  content((5.40, 3.85), anchor: "west", tiny(text(fill: warn)[DMA 直写直读]))

  unit(draw, (0.25, 2.25), (3.30, 3.52),
    tiny[*源端智能网卡 RNIC*\ 硬件卸载可靠传输层\ 分片、保序、校验、重传],
    new: true, w: 0.88pt)

  unit(draw, (3.75, 2.25), (6.80, 3.52),
    tiny[*远端智能网卡 RNIC*\ 硬件查 MTT 页转换表\ 核验 `rkey` 与地址边界],
    new: true, w: 0.88pt)

  line((3.33, 2.88), (3.72, 2.88), stroke: 0.95pt + accent, mark: arrow(accent))

  unit(draw, (0.25, 0.28), (6.80, 2.02),
    tiny[*双边语义（Send / Recv）对比单边语义（Write / Read / Atomic）*\
      双边通信需远端 CPU 预先在 `RQ` 投递 `Recv WQE` 并收 `CQE` 感知控制消息\
      单边通信凭授权 `(远端 VA, rkey)` 由远端网卡硬件直通主存，微秒级零打扰],
    bg: white, c: ink, w: 0.80pt)

  // 右栏 RoCEv2 UDP 封装及链路层 PFC 与端到端 DCQCN 双水位协同
  rect((7.30, 0.10), (W, 6.45), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((10.75, 6.12), anchor: "center", [*RoCEv2 封装与 PFC + DCQCN 无损协同*])

  unit(draw, (7.55, 4.78), (13.95, 5.75),
    tiny[*RoCEv2 协议封装与按序重传丢包敏感性*\
      以太网帧 + IP + `UDP(目的端口 4791)` + IB 传输首部 `BTH` + 载荷\
      网卡硬件回退 N 步对丢包高度敏感，单包丢失即触发整窗回退吞吐骤降],
    bg: white, c: ink, w: 0.80pt)

  unit(draw, (7.55, 2.60), (13.95, 4.55),
    tiny[*交换机缓冲双水位防线（浅水位 ECN 主动降速 + 高水位 PFC 救急）*\
      1. *浅阈值 $K_("ECN")$（常态触发）* 队列微涨即标 `CE`，远端网卡回发 `CNP`\
      2. *源端网卡 RP 降速* 收 `CNP` 按 $alpha$ 乘法削减发送速率，无 `CNP` 平滑恢复\
      3. *高阈值 $X_("off")$（极端兜底）* 逼近满溢前向上游发 `802.1Qbb PAUSE` 帧\
         暂停该无损优先级队列直至排空回落 $X_("on")$，守住零拥塞丢包底线],
    new: true, w: 0.88pt)

  unit(draw, (7.55, 0.28), (13.95, 2.38),
    tiny[*为何不能单靠逐跳 PFC 反压（三大系统风险）*\
      1. *队头阻塞与拥塞树扩散* 暂停逐跳回溯，连累同端口去往健康节点的无辜流\
      2. *环状缓冲依赖死锁* 路由瞬态环路导致多台交换机互等排空永久卡死\
      3. *网卡异常暂停风暴* 故障网卡连发暂停帧瘫痪交换网，需看门狗超时熔断],
    bg: warn.lighten(92%), c: warn, w: 0.82pt)
})
