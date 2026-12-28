// 变长因果动态负载均衡、块稀疏键值缓存跳块与分块线性注意力状态递推图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.44
  let gap = 0.39
  let W = 3 * bw + 2 * gap  // 14.10 cm

  // 面板一 变长与因果三角负载调度
  rect((0, 0.55), (bw, 5.75), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((bw / 2, 5.40), anchor: "center", [*一、变长与因果动态调度*])

  unit(draw, (0.24, 3.55), (bw - 0.24, 5.00),
    tiny[*静态顺序分配的尾块失衡*\ 因果掩码顶部行仅扫 $1$ 块\ 底部长序列行需扫全部 $T_c$ 块\ 少数核心被长尾重块拖慢],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  line((bw / 2, 3.55), (bw / 2, 3.05), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.24, 0.82), (bw - 0.24, 3.05),
    tiny[*降序或首尾折叠任务队列*\ 按有效键值块数从大到小排序\ 或将第 $i$ 行与倒数第 $i$ 行配对\ 各计算核心动态认领任务单元\ 消除波次尾部空转等待],
    new: true, w: 0.8pt)

  // 面板二 分页与块稀疏键值跳块
  let x2 = bw + gap
  rect((x2, 0.55), (x2 + bw, 5.75), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((x2 + bw / 2, 5.40), anchor: "center", text(fill: accent)[*二、块稀疏键值缓存跳块*])

  unit(draw, (x2 + 0.24, 3.55), (x2 + bw - 0.24, 5.00),
    tiny[*分页块级重要度粗筛*\ 为每页键值块维护摘要代表向量\ 用查询向量快速评估各页得分\ 保留锚点块、近邻窗口与高分块],
    bg: white, c: accent, w: 0.75pt)

  line((x2 + bw / 2, 3.55), (x2 + bw / 2, 3.05), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (x2 + 0.24, 0.82), (x2 + bw - 0.24, 3.05),
    tiny[*对齐分块粒度的内循环跳块*\ 内层循环仅遍历稀疏活跃页表\ `[页 0, 页 7, 页 19, 页 31]`\ 整页跳过低权重历史区间\ 块内保持合并访存与稠密矩阵乘],
    new: true, w: 0.8pt)

  // 面板三 分块线性注意力前缀递推
  let x3 = 2 * (bw + gap)
  rect((x3, 0.55), (x3 + bw, 5.75), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((x3 + bw / 2, 5.40), anchor: "center", [*三、分块线性注意力递推*])

  unit(draw, (x3 + 0.24, 3.55), (x3 + bw - 0.24, 5.00),
    tiny[*跨块状态矩阵前缀传递*\ 将序列按长度 $C$ 切分为宏块\ 块间递推 $d times d$ 状态矩阵\ $H_([c]) = gamma H_([c-1]) + K_([c])^top V_([c])$],
    bg: white, c: ink, w: 0.75pt)

  line((x3 + bw / 2, 3.55), (x3 + bw / 2, 3.05), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (x3 + 0.24, 0.82), (x3 + bw - 0.24, 3.05),
    tiny[*块内跨块项与局部项并行*\ 跨块历史输出 $Q_([c]) H_([c-1])$\ 块内因果项 $(Q_([c]) K_([c])^top dot.o M) V_([c])$\ 兼具 $O(N)$ 复杂度与张量核心吞吐],
    new: true, w: 0.8pt)

  content((W / 2, 0.18), anchor: "center",
    small[动态负载均衡、稀疏页表跳块与分块状态递推共同保障不规则与超长序列下的矩阵单元利用率])
})
