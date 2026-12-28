// 6.2.5 多步工具交互智能体强化学习轨迹中的动作与环境观察词元掩码及隔离沙箱图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.98

  // 顶部：多轮交错词元序列与动作掩码
  rect((0, 3.45), (W, 6.08), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((W / 2, 5.78), anchor: "center",
    small[*多轮工具交互轨迹 $tau$ 的交错词元流与策略梯度动作掩码 $m_t in {0, 1}$*])

  let bw = 2.06
  let gap = 0.24
  let segs = (
    ([任务提示 $x$], [用户问题与\ 工具接口定义], [$m_t = 0$ 屏蔽], false),
    ([动作 $a^((1))$], [内部思考并\ 生成代码调用], [$m_t = 1$ 计入], true),
    ([观察 $o^((1))$], [沙箱执行返回\ 栈回溯报错], [$m_t = 0$ 屏蔽], false),
    ([动作 $a^((2))$], [定位缺陷并\ 提交修复补丁], [$m_t = 1$ 计入], true),
    ([观察 $o^((2))$], [沙箱重跑输出\ 测试全部通过], [$m_t = 0$ 屏蔽], false),
    ([动作 $a^((3))$], [归纳修复结论\ 输出最终答复], [$m_t = 1$ 计入], true),
  )

  for i in range(6) {
    let x = 0.21 + i * (bw + gap)
    let sg = segs.at(i)
    let active = sg.at(3)
    unit(draw, (x, 4.10), (x + bw, 5.44),
      [*#sg.at(0)* \ #tiny[#sg.at(1)]],
      new: active, bg: if active { none } else { grey.lighten(20%) })
    unit(draw, (x, 3.60), (x + bw, 3.98),
      tiny(if active { text(fill: accent)[*#sg.at(2)*] } else { text(fill: ink.lighten(25%))[#sg.at(2)] }),
      bg: if active { accent.lighten(88%) } else { white },
      c: if active { accent } else { ink.lighten(45%) })
    if i < 5 {
      line((x + bw + 0.02, 4.77), (x + bw + gap - 0.02, 4.77),
        stroke: 0.75pt + ink, mark: arrow(ink))
    }
  }

  // 底部：三大核心机制模块（框宽 4.40 cm，每行不超过 15 字，高 2.95 cm 容 5 行）
  let cw = 4.40
  let cgap = 0.39

  unit(draw, (0, 0.12), (cw, 3.05),
    [*环境观察掩码准则* \ #v(3pt)
      #tiny[环境观察 $o^((k))$ 由外部沙箱返回 \
        独立于当前策略的参数分布采样 \
        仅对 $m_t = 1$ 的智能体动作词元 \
        累加比率截断与对数似然梯度 \
        避免模型拟合报错堆栈与检索噪声]],
    new: true, w: 0.9pt)

  unit(draw, (cw + cgap, 0.12), (2 * cw + cgap, 3.05),
    [*可复现确定性沙箱* \ #v(3pt)
      #tiny[容器文件系统采用写时复制快照 \
        绑定离线固定版本检索语料索引 \
        强制单步与全局超时熔断及配额 \
        封锁外部未授权网络防止状态污染 \
        支撑数千并发实例异步交互采样]],
    bg: white)

  unit(draw, (2 * (cw + cgap), 0.12), (3 * cw + 2 * cgap, 3.05),
    [*防刷分与长视界归因* \ #v(3pt)
      #tiny[验收测试置于智能体不可见分区 \
        拦截篡改断言或硬编码特判投机 \
        结合格式合规与编译通过等信号 \
        实施势函数奖励塑形防篡改最优解 \
        按步数由浅入深安排课程学习]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)

  line((3.54, 3.60), (2.20, 3.05), stroke: 0.8pt + accent, mark: arrow(accent))
  line((5.84, 3.60), (6.99, 3.05), stroke: 0.8pt + ink, mark: arrow(ink))
  line((10.44, 3.60), (11.78, 3.05), stroke: 0.8pt + warn, mark: arrow(warn))
})
