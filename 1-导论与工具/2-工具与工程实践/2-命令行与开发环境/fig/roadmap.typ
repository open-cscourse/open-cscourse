// 1.2.2 命令行与开发环境开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.22 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 1.1 系统分层与 1.2.1 科学求证闭环）*\
      #small[图形界面手工点击难以批处理复现、远端服务器无桌面环境、多项目共享主机极易陷入依赖库版本冲突]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、命令行交互基石], [*类 Unix 与流管道*],
      [目录树权限与环境变量 \ 三路标准流与重定向 \ 单一职责流式管道组合]),
    (1 * (bw + gap), [二、批处理受控自动化], [*脚本防御与作业控制*],
      [退出码与引号防分词 \ 严格防御头拦截静默错 \ 信号机制与持久会话]),
    (2 * (bw + gap), [三、跨机低延迟协同], [*语义协议与远程开发*],
      [终端与现代可扩展编辑 \ 语言服务器解耦语义 \ 密钥认证与隧道开发]),
    (3 * (bw + gap), [四、确定性环境复现], [*容器隔离与专用环境*],
      [命名空间与资源控制组 \ 分层联合写时复制机制 \ 声明式锁定与设备透传]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([固化\ 脚本], [跨机\ 操控], [环境\ 封装])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[提供一致可复现工作台])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 1.2.3 至 1.2.6 版本控制、构建、调试、测试与仿真*\
      #small[命令行管道、远程开发环境与确定性容器共同构成后续代码协作、自动化构建、内核调试与性能评测的底座]],
    new: false, w: 0.85pt)
})
