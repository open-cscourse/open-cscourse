// 基于隔离测评闭环的智能体与大模型核函数自动生成、反作弊审查与入库流程示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.30
  let gap = 0.34
  let W = 4 * bw + 3 * gap  // 14.22 cm

  let stages = (
    (0, [*1. 检索与代码合成*],
      [检索硬件规格与知识库\ 结合布局提示生成候选\ Triton / CUDA 核函数], true, accent),
    (1, [*2. 独占隔离测评*],
      [租约独占物理卡防干扰\ 子进程沙箱防崩溃污染\ 固定预热与事件级计时], false, ink),
    (2, [*3. 反作弊与核验*],
      [静态拦截违规调用现成库\ 多组随机与非整除形状\ 排查缓存复用与漏掩码], true, warn),
    (3, [*4. 择优与拆解入库*],
      [按 `fast_p` 评估正确性与加速\ 失败反例沉淀为回归集\ 语法树拆解入库或进化], false, accent),
  )

  for (idx, title, body, is_hi, col) in stages {
    let x = idx * (bw + gap)
    unit(draw, (x, 1.85), (x + bw, 4.35),
      align(center)[#text(fill: col)[#title] \ #v(4pt) #tiny(body)],
      bg: if col == warn { warn.lighten(92%) } else if is_hi { accent.lighten(91%) } else { white },
      c: col, w: 0.85pt)
    if idx < 3 {
      let x_from = x + bw
      let x_to = (idx + 1) * (bw + gap)
      line((x_from + 0.03, 3.10), (x_to - 0.03, 3.10), stroke: 0.85pt + ink, mark: arrow(ink))
    }
  }

  // 底部反馈闭环箭头（从阶段 3 回到阶段 1）
  line((2 * (bw + gap) + bw / 2, 1.85), (2 * (bw + gap) + bw / 2, 0.95),
       (bw / 2, 0.95), (bw / 2, 1.85),
       stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((bw + gap + bw / 2, 0.65), anchor: "center",
    tiny(text(fill: warn)[编译报错、数值超差或剖析瓶颈（寄存器溢出、带宽未满）结构化回传，驱动多轮进化搜索]))

  content((W / 2, 0.12), anchor: "center",
    small[单次大模型直接生成核函数极易潜伏边角错误，唯有接入严格隔离与反作弊验证闭环才能产出可用工业算子])
})
