// 配对麦克尼马尔检验剥离共性题目方差机理
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：2500 题四格列联表
  content((3.7, 5.35), title-txt(gray-s)[模型 B 答对])
  content((7.6, 5.35), title-txt(gray-s)[模型 B 答错])
  content((0.8, 3.9), title-txt(gray-s)[模型 A\ 答对])
  content((0.8, 1.7), title-txt(gray-s)[模型 A\ 答错])

  rbox(draw, (1.8, 3.0), (5.5, 4.8), [两模型同对\ $n_(11) = 1860$ 题\ (作差相消)], fill: gray-f, stroke-col: gray-s)
  rbox(draw, (5.8, 3.0), (9.5, 4.8), [A 对而 B 错\ $n_(10) = 15$ 题\ (分歧项)], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (1.8, 0.8), (5.5, 2.6), [A 错而 B 对\ $n_(01) = 45$ 题\ (分歧项)], fill: green-f, stroke-col: green-s)
  rbox(draw, (5.8, 0.8), (9.5, 2.6), [两模型同错\ $n_(00) = 580$ 题\ (作差相消)], fill: gray-f, stroke-col: gray-s)

  // 右侧：标准误对比
  rbox(draw, (10.7, 3.0), (17.3, 4.8), [未配对独立检验\ 标准误 1.21% ($p = 0.32$)\ 共性方差掩盖 +1.20% 增益], fill: orange-f, stroke-col: orange-s)
  rbox(draw, (10.7, 0.8), (17.3, 2.6), [配对麦克尼马尔检验\ 标准误 0.31% ($p < 0.001$)\ 仅聚焦 60 道分歧题], fill: green-f, stroke-col: green-s)

  line((9.5, 3.9), (10.7, 3.9), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  line((9.5, 1.7), (10.7, 1.7), stroke: 0.9pt + green-s, mark: arr(green-s))
})
