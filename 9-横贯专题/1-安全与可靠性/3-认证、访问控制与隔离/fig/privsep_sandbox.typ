// 9.1.3 特权分离多进程重构与从进程内 SFI 到微虚拟机的纵深沙箱隔离谱系图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.05 cm

  // 上半部：特权分离架构（OpenSSH sshd / 多进程浏览器 Site Isolation）
  rect((0, 3.40), (14.05, 6.38), radius: 0.12, fill: accent.lighten(96%), stroke: 0.9pt + accent)
  content((7.02, 6.08), anchor: "center", text(fill: accent)[*特权分离架构范式（以 OpenSSH 守护进程与现代浏览器站点级进程隔离为代表）*])

  unit(draw, (0.20, 3.66), (2.40, 5.66),
    align(center)[#small[*外部不可信流*]\ #tiny[SSH 握手报文\ 跨站 HTML/JS\ 复杂媒体字形]],
    bg: warn.lighten(90%), c: warn)

  // 受限工作沙箱群（TCB 之外）
  rect((2.80, 3.58), (8.64, 5.74), radius: 0.10, fill: white, stroke: (paint: ink, thickness: 0.85pt, dash: "dashed"))
  content((5.72, 5.50), anchor: "center", tiny[*无特权沙箱工作进程池（剥离出 TCB 之外）*])

  unit(draw, (2.98, 3.74), (5.64, 5.20),
    align(center)[#tiny[*网络/站点 A 工作核*\ 空 `chroot` 非特权户\ `seccomp` 禁 `exec`]],
    bg: grey, c: ink)

  unit(draw, (5.82, 3.74), (8.46, 5.20),
    align(center)[#tiny[*站点 B 独立渲染核*\ 按源隔离虚拟地址\ 阻断同进程侧信道]],
    bg: grey, c: ink)

  line((2.40, 4.66), (2.98, 4.66), stroke: 0.85pt + warn, mark: arrow(warn))

  // 窄类型化 IPC 与最小 TCB 特权监控核
  rect((9.84, 3.58), (13.86, 5.74), radius: 0.10, fill: ok.lighten(93%), stroke: 0.95pt + ok)
  content((11.85, 5.50), anchor: "center", tiny(text(fill: ok)[*极小特权监控核（TCB 内）*]))

  unit(draw, (10.02, 3.74), (13.68, 5.20),
    align(center)[#tiny[*可审计 Monitor / Broker*\ 独占私钥与文件网络权\ 严验窄管道结构化请求]],
    bg: white, c: ok)

  line((8.64, 4.47), (10.02, 4.47), stroke: 0.9pt + ok, mark: arrow(ok))
  content((9.33, 4.94), anchor: "center", align(center, tiny(text(fill: ok)[窄类型化\ IPC 仲裁])))

  // 下半部：四层纵深沙箱隔离技术谱系与性能-攻击面权衡
  rect((0, 0.08), (14.05, 3.14), radius: 0.12, fill: grey.lighten(45%), stroke: 0.85pt + ink)
  content((7.02, 2.86), anchor: "center", [*纵深沙箱隔离技术谱系（自左向右调用开销递增，共享宿主机内核攻击面递减）*])

  let sw = 3.25
  let sgap = 0.21
  let specs = (
    (0.21, [*进程内 SFI (Wasm)*],
      [结构化控制流加类型栈\ `base+(addr&mask)` 寻址\ 纳秒级，防同进程侧信道], accent),
    (0.21 + (sw + sgap), [*系统调用沙箱*],
      [`seccomp-bpf` 白名单过滤\ Landlock/Capsicum 模式\ 微秒级，共享宿主宏内核], accent),
    (0.21 + 2 * (sw + sgap), [*容器命名空间 (4.1.13)*],
      [命名空间隔离视图与配额\ 只读根文件加降权能力集\ 仍暴露宿主机系统调用面], gold),
    (0.21 + 3 * (sw + sgap), [*微虚拟机 / 用户态核*],
      [Firecracker 或 gVisor 核\ 独立客体核运行租户代码\ 宿主机内核暴露面缩至极小], ok),
  )

  for (x, title, desc, col) in specs {
    unit(draw, (x, 0.26), (x + sw, 2.56),
      align(center)[#small(text(fill: col)[#title])\ #v(2pt) #tiny(desc)],
      bg: white, c: col, w: 0.85pt)
  }
})
