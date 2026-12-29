#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.1, 0.2), (8.2, 7.2), radius: 0.12, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((4.15, 6.82), anchor: "center", [自治系统内 OSPF 最短路与 ECMP])

  box(draw, (0.4, 3.40), (2.4, 5.10), small[叶节点\ L1])
  box(draw, (3.0, 5.25), (5.3, 6.35), small[脊 S1（开销 2）], hi: true)
  box(draw, (3.0, 3.70), (5.3, 4.80), small[脊 S2（开销 2）], hi: true)
  box(draw, (3.0, 2.15), (5.3, 3.25), small[脊 S3（开销 5）], muted: true)
  box(draw, (5.9, 3.40), (7.9, 5.10), small[叶节点\ L2])

  line((2.42, 4.65), (2.98, 5.75), stroke: 0.9pt + accent, mark: arrow(accent))
  line((2.42, 4.25), (2.98, 4.25), stroke: 0.9pt + accent, mark: arrow(accent))
  line((2.42, 3.85), (2.98, 2.75), stroke: (paint: ink.lighten(40%), thickness: 0.75pt, dash: "dashed"))
  line((5.32, 5.75), (5.88, 4.65), stroke: 0.9pt + accent, mark: arrow(accent))
  line((5.32, 4.25), (5.88, 4.25), stroke: 0.9pt + accent, mark: arrow(accent))

  box(draw, (0.4, 0.55), (7.9, 1.80), small[洪泛 LSA 算最短路，五元组哈希同流保序])

  rect((8.6, 0.2), (17.3, 7.2), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((12.95, 6.82), anchor: "center", text(fill: accent)[域间 BGP-4 路径防环与商业策略])

  box(draw, (8.85, 4.95), (12.45, 6.30), small[源 AS 100\ 优选高偏好路径], hi: true)
  box(draw, (13.15, 4.95), (17.05, 6.30), small[付费上游 AS 200\ `[200,400]` 权 100], err: true)
  box(draw, (8.85, 2.95), (13.25, 4.30), small[免费对等 AS 300\ `[300,350,400]` 权 150], hi: true)
  box(draw, (13.90, 2.95), (17.05, 4.30), small[目的 AS 400\ 通告前缀])

  line((13.13, 5.62), (12.47, 5.62), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))
  line((15.45, 4.32), (15.45, 4.93), stroke: 0.8pt + bad, mark: arrow(bad))
  line((13.88, 3.62), (13.27, 3.62), stroke: 0.9pt + accent, mark: arrow(accent))
  line((10.65, 4.32), (10.65, 4.93), stroke: 0.95pt + accent, mark: arrow(accent))

  box(draw, (8.9, 0.55), (17.0, 2.50), small[`AS_PATH` 立即丢弃含本网号环路通告\ `LOCAL_PREF` 商业偏好优先于单纯 AS 跳数])
})
