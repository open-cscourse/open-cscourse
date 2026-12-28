// 三类主流核函数编程语言在抽象层级、存储布局控制力与跨平台移植成本上的生态定位对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.50
  let gap = 0.36
  let W = 3 * cw + 2 * gap  // 14.22 cm

  let cols = (
    (0, [*线程与核内指令级语言*], [CUDA C++ / HIP / Ascend C],
      [*暴露层级*\ 单个线程或核内计算搬运队列\ 手工管理全部存储层次与同步],
      [*优势与代价*\ 第一时间调用新硬件异步特性\ 代码冗长，跨厂商迁移须重写],
      false, ink),
    (1, [*显式层次化块操作语言*], [TileLang / CuTe 块级方言],
      [*暴露层级*\ 以张量块为原语，同时显式声明\ 共享内存、寄存器片段与流水线],
      [*优势与代价*\ 兼顾紧凑语法与生产者消费者流水\ 需理解目标硬件存储与布局组合],
      true, accent),
    (2, [*全自动块级编程语言*], [Triton 及多芯片扩展生态],
      [*暴露层级*\ 仅暴露全局指针与逻辑张量分块\ 共享内存与屏障全由编译器托管],
      [*优势与代价*\ 开发效率最高、跨芯片最易移植\ 极细粒度线程束角色分化较受限],
      true, accent),
  )

  for (idx, title, ex, box1, box2, is_hi, col) in cols {
    let x = idx * (cw + gap)
    rect((x, 0.72), (x + cw, 5.45), radius: 0.12, stroke: 0.85pt + col,
      fill: if is_hi { accent.lighten(96%) } else { grey.lighten(55%) })
    content((x + cw / 2, 5.08), anchor: "center", text(fill: col)[#title])
    content((x + cw / 2, 4.68), anchor: "center", tiny(text(fill: ink.lighten(20%))[代表体系为 #ex]))
    unit(draw, (x + 0.22, 2.90), (x + cw - 0.22, 4.38), tiny(box1), bg: white, c: col, w: 0.75pt)
    unit(draw, (x + 0.22, 0.98), (x + cw - 0.22, 2.60), tiny(box2),
      bg: if idx == 1 { accent.lighten(90%) } else { white }, c: col, w: 0.75pt)
  }

  line((1.2, 0.34), (W - 1.2, 0.34), stroke: 0.85pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.72))
  content((1.1, 0.34), anchor: "east", tiny[*极致底层控制*])
  content((W - 1.1, 0.34), anchor: "west", tiny[*极致开发效率*])
  content((W / 2, 0.02), anchor: "center", small[现代算子栈通常以全自动块级语言覆盖长尾融合算子，在极少数核心算子上辅以显式块语言或底层指令])
})
