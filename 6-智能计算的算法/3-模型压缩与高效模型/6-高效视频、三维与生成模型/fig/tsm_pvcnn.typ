// 6.3.6 视频零参数时间移位 TSM 与三维点体素双分支 PVCNN 对比图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左半区 视频零参数时间移位模块 TSM
  rect((0.0, 0.0), (6.68, 5.55), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((3.34, 5.22), [*视频零参数时间移位模块 TSM*])
  content((3.34, 4.82), tiny[当前帧 $t$ 沿通道切分移位（零额外参数、零额外乘加）])

  // 绘制移位后帧 t 的 6 个通道槽位
  let cx0 = 0.78
  let cw = 0.87
  unit(draw, (cx0, 3.52), (cx0 + cw - 0.06, 4.46), tiny[$C_1$ \ 来自 \ $t - 1$], new: true)
  unit(draw, (cx0 + cw, 3.52), (cx0 + 2 * cw - 0.06, 4.46), tiny[$C_2$ \ 来自 \ $t + 1$], bg: warn.lighten(90%), c: warn)
  for i in range(2, 6) {
    let lx = cx0 + i * cw
    unit(draw, (lx, 3.52), (lx + cw - 0.06, 4.46), tiny[$C_#(i + 1)$ \ 保持 \ 帧 $t$], bg: white)
  }

  content((3.34, 3.16), tiny[离线双向融合过去未来，在线流式仅单向移入 $t - 1$ 缓存])
  line((3.34, 2.95), (3.34, 2.45), stroke: 0.9pt + accent, mark: arrow(accent))

  unit(
    draw, (0.38, 1.42), (6.30, 2.42),
    [*接续标准二维逐帧卷积 $1 times k times k$* \ #tiny[跨通道线性组合时自动混合 $t - 1, t, t + 1$ 帧特征]],
    new: true,
  )
  unit(
    draw, (0.38, 0.22), (6.30, 1.20),
    tiny[残差旁路移位保留本帧大部分原通道 \ 避免原地移位损害主干二维空间表征],
    bg: white,
  )

  // 右半区 三维点与体素双分支 PVCNN
  rect((6.95, 0.0), (13.85, 5.55), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((10.40, 5.22), [*三维点与体素双分支感知 PVCNN*])
  content((10.40, 4.82), tiny[解耦细粒度几何边缘保真与粗粒度规整邻域聚合])

  // 输入点云
  unit(draw, (7.14, 2.30), (8.72, 3.55), tiny[*无序点云* \ $N$ 个空间点 \ 坐标与特征])

  // 上分支 逐点 MLP
  line((8.72, 3.22), (9.14, 4.00), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(
    draw, (9.16, 3.45), (11.96, 4.52),
    tiny[*细粒度点分支 MLP* \ 连续顺序访存 $O(N)$ \ 保留无损锋利几何边缘],
    new: true,
  )

  // 下分支 低分辨率体素卷积
  line((8.72, 2.62), (9.14, 1.85), stroke: 0.85pt + ink, mark: arrow(ink))
  unit(
    draw, (9.16, 1.32), (11.96, 2.52),
    tiny[*低分辨率体素分支* \ $32^3$ 网格规整三维卷积 \ 三线性插值反体素化],
    bg: white,
  )

  // 汇聚相加
  line((11.96, 3.98), (12.32, 3.22), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.96, 1.92), (12.32, 2.62), stroke: 0.85pt + ink, mark: arrow(ink))
  unit(draw, (12.34, 2.30), (13.68, 3.55), tiny[*逐点相加* \ 融合全局 \ 局部细节], new: true)

  unit(
    draw, (7.14, 0.22), (13.68, 1.12),
    tiny[规避高分辨率稠密体素 $O(V^3)$ 显存膨胀 \ 同时消除纯点集随机邻居搜索带宽瓶颈],
    bg: white,
  )
})
