// 多轮工具交互轨迹的观察词元掩码与隔离验证沙箱架构。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((8.9, 6.7), anchor: "center",
    text(fill: blue_fg)[多轮交错轨迹仅对 $m_t = 1$ 的智能体动作词元回传策略梯度])

  let bw = 2.65
  let gap = 0.38
  let segs = (
    ([任务提示], [$x$], [$m_t = 0$], slate_fg, slate_bg),
    ([思考调用], [$a^((1))$], [$m_t = 1$], blue_fg, blue_bg),
    ([环境报错], [$o^((1))$], [$m_t = 0$], slate_fg, slate_bg),
    ([定位修补], [$a^((2))$], [$m_t = 1$], blue_fg, blue_bg),
    ([执行输出], [$o^((2))$], [$m_t = 0$], slate_fg, slate_bg),
    ([提交总结], [$a^((3))$], [$m_t = 1$], blue_fg, blue_bg),
  )

  for i in range(6) {
    let x = i * (bw + gap)
    let sg = segs.at(i)
    box_node(draw, (x, 4.1), (x + bw, 6.2),
      [#sg.at(0) #sg.at(1) \ #note[#sg.at(2)]],
      fg: sg.at(3), bg: sg.at(4))
    if i < 5 {
      line((x + bw, 5.15), (x + bw + gap, 5.15), stroke: 0.75pt + slate_fg, mark: arrow(slate_fg))
    }
  }

  // 底部三模块：确定性容器沙箱、权限隔离边界、只读隐藏测试分区
  box_node(draw, (0.0, 0.6), (5.4, 3.1),
    [写时复制容器沙箱 \ #note[固定检索索引与资源配额 \ 单步与全局超时熔断]],
    fg: blue_fg, bg: blue_bg)

  box_node(draw, (6.2, 0.6), (11.6, 3.1),
    [权限隔离边界 \ #note[交互期剥离历史提交记录 \ 补丁提交后回收终端写权]],
    fg: orange_fg, bg: orange_bg)

  box_node(draw, (12.4, 0.6), (17.8, 3.1),
    [只读隐藏测试分区 \ #note[独立挂载验收测试套件 \ 阻断篡改断言投机刷分]],
    fg: green_fg, bg: green_bg)

  line((4.35, 4.1), (2.7, 3.1), stroke: 0.8pt + blue_fg, mark: arrow(blue_fg))
  line((3.5, 3.1), (7.38, 4.1), stroke: 0.8pt + slate_fg, mark: arrow(slate_fg))
  line((5.4, 1.85), (6.2, 1.85), stroke: 0.85pt + orange_fg, mark: arrow(orange_fg))
  line((11.6, 1.85), (12.4, 1.85), stroke: 0.85pt + green_fg, mark: arrow(green_fg))
  line((15.1, 3.1), (16.47, 4.1), stroke: 0.85pt + green_fg, mark: arrow(green_fg))
})
