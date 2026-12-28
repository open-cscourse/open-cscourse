// 循环调度搜索与块和线程层硬件落地。左侧展示同一 512 阶矩阵乘在 64 KiB 片上暂存器约束下
// 三组调度的吞吐落差与自动搜索；右侧展示 16×16×16 微块张量化匹配及多级预取的寄存器硬边界。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏（宽 6.4 cm，内框宽 6.0 cm，tiny 每行不超过 26 字）
  rect((0.0, 0.0), (6.4, 5.4), radius: 0.12, stroke: 0.8pt + ink, fill: luma(250))
  content((3.2, 5.12), text(size: 6.5pt, weight: "bold")[
    同一 512 阶矩阵乘的分块调度（64 KiB 片上暂存器上限）
  ])

  unit(draw, (0.2, 3.74), (6.2, 4.78), align(center)[
    #text(weight: "bold")[瘦小分块 4×4×4（片上仅占 64 B，复用不足）]\
    #tiny[片外输入反复重读共 128 MiB，算术强度每字节 2.0 次运算]
  ], bg: white)

  unit(draw, (0.2, 2.46), (6.2, 3.52), align(center)[
    #text(weight: "bold", fill: accent)[均衡分块 128×128×64（占 32 KiB，吞吐高数十倍）]\
    #tiny[片外读取骤降至 4 MiB（缩减 32 倍），强度升至 56.9 次]
  ], new: true, bg: white)

  unit(draw, (0.2, 1.22), (6.2, 2.24), align(center)[
    #text(weight: "bold", fill: warn)[超限分块 256×256×128（需 128 KiB，越过红线）]\
    #tiny[超出 64 KiB 片上暂存器硬上限，编译期静态校验直接淘汰]
  ], bad: true, bg: white)

  unit(draw, (0.2, 0.18), (6.2, 1.02), align(center)[
    #tiny[多面体距离向量把守重排合法性；模拟退火在 256 组候选中]\
    #tiny[仅评估 28 次即逼近全局最优配置]
  ], bg: grey)

  // 右栏（6.65 .. 13.4，宽 6.75 cm，内框宽 6.3 cm，tiny 每行不超过 27 字）
  rect((6.65, 0.0), (13.4, 5.4), radius: 0.12, stroke: 0.8pt + accent, fill: accent.lighten(96%))
  content((10.02, 5.12), text(size: 6.5pt, weight: "bold", fill: accent)[
    块与线程层张量化匹配及多级预取寄存器折中
  ])

  unit(draw, (6.88, 3.22), (9.52, 4.78), align(center)[
    #text(weight: "bold")[最内层循环子树]\
    #tiny[微块固定 16×16×16]\
    #tiny[仿射下标与乘加归约]\
    #tiny[片上域且 16 B 对齐]
  ], bg: white)

  line((9.52, 4.0), (10.38, 4.0), stroke: 1.0pt + accent, mark: arrow(accent))
  content((9.95, 4.24), tiny(text(fill: accent, weight: "bold")[张量化]))

  unit(draw, (10.38, 3.22), (13.18, 4.78), align(center)[
    #text(weight: "bold", fill: accent)[单条矩阵原语]\
    #tiny[单步 4096 次乘加]\
    #tiny[异步搬运装填片上块]\
    #tiny[按依赖注入等待屏障]
  ], new: true, bg: white)

  unit(draw, (6.88, 1.66), (13.18, 2.98), align(center)[
    #text(weight: "bold", fill: accent)[对齐格推导宽向量加载与多级加载前置流水]\
    #tiny[整除格证明 16 字节对齐，将 8 次读取合为 128 位宽向量指令]\
    #tiny[序言提前装填共享内存环形槽位，掩盖 300 至 500 周期延迟]
  ], new: true, bg: white)

  unit(draw, (6.88, 0.18), (13.18, 1.46), align(center)[
    #text(weight: "bold", fill: warn)[物理寄存器配额（单核 65536 个，单线程上限 255 个）]\
    #tiny[单线程寄存器从 96 涨到 192 时，驻留线程束从 21 束跌至 10 束]\
    #tiny[越过 255 硬上限即触发寄存器溢出回片外局部内存，吞吐骤降]
  ], bad: true, bg: white)
})
