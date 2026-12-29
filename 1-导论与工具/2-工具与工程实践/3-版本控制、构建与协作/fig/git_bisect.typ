// 回归故障引入点在提交历史上的 Git Bisect 对数二分定位
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 顶部线性提交时间轴（8 个代表节点示意折半收敛）
  let xs = (0.3, 2.4, 4.5, 6.6, 8.7, 10.8, 12.9, 15.0)
  let labels = ("c0", "c1", "c2", "c3", "c4", "c5", "c6", "c7")
  let states = ("通过", "通过", "通过", "通过", "通过", "首坏", "失败", "失败")

  for i in range(8) {
    let x = xs.at(i)
    let is_bad = i >= 5
    let is_first = i == 5
    let bg_c = if is_first { bad.lighten(85%) } else if is_bad { bad.lighten(93%) } else { okc.lighten(90%) }
    let st_c = if is_bad { bad } else { okc }
    unit(draw, (x, 3.65), (x + 1.65, 5.05),
      small[*#raw(labels.at(i))*\ #states.at(i)], bg: bg_c, c: st_c, w: if is_first { 1.1pt } else { 0.8pt })
    if i > 0 {
      line((x, 4.35), (xs.at(i - 1) + 1.65, 4.35), stroke: 0.75pt + ink, mark: arrow(ink))
    }
  }

  // 三步对数折半探测标注框（按提交位置排列使引线互不交叉）
  unit(draw, (0.3, 1.55), (5.3, 2.85),
    small[*第 1 探 `mid = c3`*\ 测试通过 下界移至 `c3`], bg: white, c: accent)

  unit(draw, (5.8, 1.55), (11.0, 2.85),
    small[*第 3 探 `mid = c4`*\ 测试通过 锁定首坏 `c5`], new: true)

  unit(draw, (11.5, 1.55), (16.65, 2.85),
    small[*第 2 探 `mid = c5`*\ 测试失败 上界收至 `c5`], bg: white, c: bad)

  line((2.8, 2.85), (7.42, 3.65), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"), mark: arrow(accent))
  line((8.4, 2.85), (9.52, 3.65), stroke: (paint: okc, thickness: 0.8pt, dash: "dashed"), mark: arrow(okc))
  line((14.05, 2.85), (11.62, 3.65), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))

  content((8.45, 0.75), anchor: "center",
    small[每次实测砍掉一半嫌疑区间，1024 次历史提交仅需 10 次自动化探测即可精确锁定回归根因])
})
