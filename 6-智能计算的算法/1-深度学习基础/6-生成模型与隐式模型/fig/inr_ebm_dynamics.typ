// 6.1.6 隐式神经表示连续坐标映射网络与能量模型对比散度平衡态动力学。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((4.45, 5.05), anchor: "center", [隐式神经表示（连续坐标场网络）])

  unit(draw, (0.15, 1.85), (2.55, 3.55),
    align(center)[空间坐标\ #tiny[$(x, y, z)$]], bg: grey, c: ink)

  unit(draw, (3.15, 1.65), (5.85, 3.75),
    align(center)[坐标感知机\ #small[$F_theta$]], new: true)

  unit(draw, (6.45, 1.85), (8.95, 3.55),
    align(center)[连续场量\ #tiny[密度与辐射]], bg: ok_col.lighten(93%), c: ok_col)

  line((2.55, 2.7), (3.15, 2.7), stroke: 0.85pt + ink, mark: arrow(ink))
  line((5.85, 2.7), (6.45, 2.7), stroke: 0.85pt + accent, mark: arrow(accent))
  content((4.55, 0.82), anchor: "center",
    tiny[用网络参数隐式编码任意分辨率连续几何与外观])

  line((9.45, 0.35), (9.45, 5.15), stroke: 0.6pt + ink.lighten(65%))

  content((13.6, 5.05), anchor: "center", [能量模型对比散度平衡态动力学])

  line((10.1, 1.5), (17.2, 1.5), stroke: 0.75pt + ink, mark: arrow(ink))
  line((10.1, 1.5), (10.1, 4.45), stroke: 0.75pt + ink, mark: arrow(ink))
  content((10.3, 4.58), anchor: "west", tiny[能量 $E_theta (x)$])

  bezier((10.4, 3.6), (13.6, 2.8), (11.6, 1.4), (12.8, 1.6), stroke: 1.15pt + accent)
  bezier((13.6, 2.8), (16.9, 2.9), (14.5, 4.1), (15.8, 3.9), stroke: 1.15pt + accent)

  line((12.1, 2.55), (12.1, 1.75), stroke: 0.95pt + ok_col, mark: arrow(ok_col))
  content((12.1, 2.85), anchor: "center", tiny(text(fill: ok_col)[压低真样本]))

  line((15.1, 3.35), (15.1, 4.15), stroke: 0.95pt + bad, mark: arrow(bad))
  content((15.1, 4.42), anchor: "center", tiny(text(fill: bad)[抬高伪样本]))

  bezier((14.8, 3.55), (12.4, 2.05), (14.0, 3.2), (13.2, 2.3),
    stroke: (paint: ink, thickness: 0.85pt, dash: "dashed"), mark: arrow(ink))
  content((13.65, 0.82), anchor: "center",
    tiny[朗之万动力学沿 $-nabla_x E_theta (x)$ 采样低能平衡谷])
})
