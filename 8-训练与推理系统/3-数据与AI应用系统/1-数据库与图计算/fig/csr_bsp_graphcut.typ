// 8.3.1 CSR 稀疏图存储、BSP 超步消息同步以及幂律图边切分对比顶点切分 GAS 图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏 CSR 紧凑数组与 BSP 超步执行模型 (x: 0.0 .. 6.75, y: 0.0 .. 6.80)
  rect((0.0, 0.0), (6.75, 6.80), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((3.375, 6.46), anchor: "center", text(weight: "bold", fill: accent, [CSR 压缩稀疏行与 BSP 超步同步]))

  unit(draw, (0.22, 5.25), (6.53, 6.12), bg: white, c: accent, [
    #tiny[*CSR 连续平坦数组（消除链表指针开销）*\ 顶点 `u` 出边即 `col_idx[row_ptr[u]:row_ptr[u+1]]`]
  ])
  unit(draw, (0.22, 4.54), (6.53, 5.10), bg: accent.lighten(92%), c: accent, [
    #tiny[`row_ptr` 偏移 (`|V|+1`) #h(6pt) `[ 0 | 3 | 4 | 6 | 7 ]`]
  ])
  unit(draw, (0.22, 3.84), (6.53, 4.40), bg: white, c: accent, [
    #tiny[`col_idx` 邻居 (`|E|`) #h(4pt) `[ 1, 2, 3 | 2 | 0, 3 | 0 ]`]
  ])

  line((0.22, 3.60), (6.53, 3.60), stroke: (paint: grey.darken(25%), thickness: 0.7pt, dash: "dashed"))

  content((3.375, 3.32), anchor: "center", small(text(weight: "bold", fill: ink, [Pregel 顶点中心超步（Superstep）闭环])))

  unit(draw, (0.22, 1.62), (2.10, 3.00), bg: white, c: accent, [
    #tiny[*1. 局部计算*\ 调 `compute`\ 读上步消息\ 更新或休眠]
  ])
  unit(draw, (2.34, 1.62), (4.38, 3.00), bg: amb.lighten(92%), c: amb, [
    #tiny[*2. 消息合并*\ 凭结合律做\ 本地预归约\ 批量跨网发]
  ])
  unit(draw, (4.62, 1.62), (6.53, 3.00), bg: okc.lighten(90%), c: okc, [
    #tiny[*3. 全局屏障*\ 全员收齐后\ 进下一超步\ 全休眠终止]
  ])

  line((2.10, 2.31), (2.34, 2.31), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.38, 2.31), (4.62, 2.31), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (0.22, 0.20), (6.53, 1.38), bg: white, c: ink, [
    #tiny[*缓存优化* 按广度优先或社区聚类重排顶点编号\ 令相邻顶点编号紧凑相连，提升处理器缓存行命中率]
  ])

  // 右栏 幂律超级枢纽下的边切分对比顶点切分 GAS (x: 7.02 .. 14.20, y: 0.0 .. 6.80)
  rect((7.02, 0.0), (14.20, 6.80), radius: 0.12, fill: soft, stroke: 0.8pt + okc)
  content((10.61, 6.46), anchor: "center", text(weight: "bold", fill: okc, [幂律枢纽边切分瓶颈与顶点切分 GAS]))

  // 上半 传统边切分 Edge-Cut
  rect((7.24, 3.74), (13.98, 6.12), radius: 0.10, fill: white, stroke: 0.75pt + warn)
  content((10.61, 5.84), anchor: "center", tiny(text(weight: "bold", fill: warn, [传统边切分（Edge-Cut 按顶点分机，切断跨机边）])))

  unit(draw, (7.44, 4.38), (10.12, 5.52), bg: warn.lighten(88%), c: warn, [
    #tiny[*机器 1（百万度枢纽 H）*\ 独占扫描百万条关联边\ 造成全局屏障严重拖尾]
  ])
  unit(draw, (11.42, 4.98), (13.78, 5.50), bg: soft, c: ink, [
    #tiny[机器 2（低度顶点）]
  ])
  unit(draw, (11.42, 4.36), (13.78, 4.88), bg: soft, c: ink, [
    #tiny[机器 3（低度顶点）]
  ])

  line((10.12, 5.30), (11.42, 5.30), stroke: 1.0pt + warn, mark: arrow(warn))
  line((10.12, 5.12), (11.42, 5.16), stroke: 1.0pt + warn, mark: arrow(warn))
  line((10.12, 4.72), (11.42, 4.70), stroke: 1.0pt + warn, mark: arrow(warn))
  line((10.12, 4.54), (11.42, 4.52), stroke: 1.0pt + warn, mark: arrow(warn))
  content((10.61, 4.02), anchor: "center", tiny(text(fill: warn, [海量跨机切边汇聚单机，计算与网卡双双拥塞])))

  // 下半 PowerGraph 顶点切分 Vertex-Cut + GAS
  rect((7.24, 0.20), (13.98, 3.50), radius: 0.10, fill: white, stroke: 0.75pt + okc)
  content((10.61, 3.22), anchor: "center", tiny(text(weight: "bold", fill: okc, [PowerGraph 顶点切分（Vertex-Cut 按边分机，复制枢纽镜像）])))

  unit(draw, (7.44, 1.94), (9.44, 2.94), bg: okc.lighten(88%), c: okc, [
    #tiny[*机器 1*\ 主顶点 `Master`\ 管 `1/P` 本地边]
  ])
  unit(draw, (9.80, 1.94), (11.68, 2.94), bg: accent.lighten(92%), c: accent, [
    #tiny[*机器 2*\ 镜像 `Mirror`\ 管 `1/P` 本地边]
  ])
  unit(draw, (12.02, 1.94), (13.78, 2.94), bg: accent.lighten(92%), c: accent, [
    #tiny[*机器 3*\ 镜像 `Mirror`\ 管 `1/P` 本地边]
  ])

  line((9.80, 2.58), (9.44, 2.58), stroke: 0.9pt + okc, mark: arrow(okc))
  line((9.44, 2.28), (9.80, 2.28), stroke: 0.9pt + amb, mark: arrow(amb))
  line((12.02, 1.94), (8.60, 1.94), stroke: (paint: okc, thickness: 0.8pt, dash: "dashed"), mark: arrow(okc))

  unit(draw, (7.44, 0.36), (13.78, 1.66), bg: okc.lighten(94%), c: okc, [
    #tiny[*GAS 三步分解* 各机 `Gather` 归约本地 `1/P` 边并发 `1` 个累加值\ 主顶点 `Apply` 更新后广播回镜像，通信压至 $2(P-1)$ 条标量消息]
  ])
})
