// 8.3.3 高吞吐异构解耦合成数据系统架构图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部离线与在线目标对比提示条 (x: 0.0..14.2, y: 7.05..8.00)
  unit(draw, (0.0, 7.05), (14.2, 8.00), bg: soft, c: ink, [
    #small[*离线大规模合成流水线系统目标*（免受在线交互毫秒级 `TTFT/TPOT` 延迟约束）]\
    #tiny[以每百万合格词元总吞吐率与单条通过验证唯一样本综合成本为核心指标，实施超大并发批解码与生成验证异构解耦]
  ])

  // 模块 1 种子编排与前缀聚类 (x: 0.0..2.80, y: 2.20..6.65)
  rect((0.0, 2.20), (2.80, 6.65), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((1.40, 6.30), anchor: "center", small[*1. 种子与前缀编排*])
  unit(draw, (0.18, 4.55), (2.62, 5.92), bg: white, c: accent, [
    #small[*种子池与角色库*]\
    #tiny[源文档、指令种子\ 与演化模板组装]
  ])
  unit(draw, (0.18, 2.45), (2.62, 4.25), bg: accent.lighten(92%), c: accent, [
    #small[*按共享前缀分桶*]\
    #tiny[同源文档或同提示\ $k$ 路请求聚簇派发\ 提升前缀缓存命中]
  ])

  line((2.80, 4.42), (3.18, 4.42), stroke: 0.85pt + accent, mark: arrow(accent))

  // 模块 2 GPU 高吞吐批推理集群 (x: 3.18..6.78, y: 2.20..6.65)
  rect((3.18, 2.20), (6.78, 6.65), radius: 0.12, fill: amb.lighten(95%), stroke: 0.8pt + amb)
  content((4.98, 6.30), anchor: "center", text(weight: "bold", fill: amb, small[2. GPU 批推理采样集群]))
  unit(draw, (3.38, 4.55), (6.58, 5.92), bg: white, c: amb, [
    #small[*前缀键值缓存复用*]\
    #tiny[长提示与源文档单次预填充\ 键值页跨 $k$ 分支零拷贝共享]
  ])
  unit(draw, (3.38, 2.45), (6.58, 4.25), bg: amb.lighten(90%), c: amb, [
    #small[*超大批量连续批处理*]\
    #tiny[数百并发序列摊薄权重读取\ 计算强度逼近 `5.2.3` 屋顶线]
  ])

  line((6.78, 4.42), (7.16, 4.42), stroke: 0.85pt + amb, mark: arrow(amb))

  // 模块 3 异步消息队列缓冲 (x: 7.16..9.12, y: 2.20..6.65)
  rect((7.16, 2.20), (9.12, 6.65), radius: 0.12, fill: grey, stroke: 0.8pt + ink)
  content((8.14, 6.30), anchor: "center", small[*3. 异步解耦*])
  unit(draw, (7.32, 2.45), (8.96, 5.92), bg: white, c: ink, [
    #small[*消息队列*]\
    #tiny[候选落盘\ 吸收抖动\ 防慢测试\ 阻塞 GPU\ 断点续跑]
  ])

  line((9.12, 5.30), (9.48, 5.30), stroke: 0.85pt + okc, mark: arrow(okc))

  // 模块 4 CPU 隔离沙箱验证池 (x: 9.48..14.20, y: 4.18..6.65)
  rect((9.48, 4.18), (14.20, 6.65), radius: 0.12, fill: okc.lighten(95%), stroke: 0.8pt + okc)
  content((11.84, 6.30), anchor: "center", text(weight: "bold", fill: okc, small[4. CPU 弹性沙箱验证池（千核并发）]))
  unit(draw, (9.65, 4.38), (11.76, 5.92), bg: white, c: okc, [
    #small[*安全隔离沙箱*]\
    #tiny[`4.1.13` 命名空间\ 禁网与只读挂载\ 秒级超时配额]
  ])
  unit(draw, (11.92, 4.38), (14.03, 5.92), bg: white, c: okc, [
    #small[*确定性验证器*]\
    #tiny[代码编译加单测\ 符号代数求解\ 形式化证明核验]
  ])

  // 验证池向下输出合格样本 (通过率 p_pass)
  line((11.84, 4.18), (11.84, 3.72), stroke: 0.85pt + okc, mark: arrow(okc))
  content((13.02, 3.95), anchor: "center", tiny[通过率 $p_"pass"$])

  // 模块 5 双层多样性去重流水线 (x: 9.48..14.20, y: 2.20..3.72)
  unit(draw, (9.48, 2.20), (14.20, 3.72), bg: purp.lighten(93%), c: purp, [
    #small[*5. 双层多样性去重（保留率 $r_"dedup"$）*]\
    #tiny[`MinHash LSH` 剔除词面克隆\ 语义嵌入聚类截断同质模板]
  ])

  // 底部合格数据湖与上游饱和簇反馈闭环 (y: 0.15..1.65)
  line((11.84, 2.20), (11.84, 1.65), stroke: 0.85pt + purp, mark: arrow(purp))

  unit(draw, (7.16, 0.15), (14.20, 1.65), bg: okc.lighten(90%), c: okc, [
    #small[*6. 合格合成数据湖（`Parquet` 列式分片加血缘清单）*]\
    #tiny[单条合格唯一样本有效成本 $C_"eff" = (C_"GPU" + C_"CPU") / (p_"pass" dot r_"dedup")$]
  ])

  // 饱和簇密度回传箭头 -> 1. 种子编排
  unit(draw, (0.0, 0.15), (6.55, 1.65), bg: soft, c: purp, [
    #small[*语义簇饱和度动态反馈闭环*]\
    #tiny[实时统计入库样本簇密度，对高饱和簇降低上游种子采样权重以拓宽长尾覆盖]
  ])
  line((7.16, 0.90), (6.55, 0.90), stroke: 0.8pt + purp, mark: arrow(purp))
  line((1.40, 1.65), (1.40, 2.20), stroke: 0.8pt + purp, mark: arrow(purp))
})
