// 端侧流式分布演进下的三类持续学习防遗忘机制对比
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 路线 1：弹性权重固化 EWC
  rect((0.0, 0.2), (5.5, 5.4), radius: 0.16, fill: grey_f, stroke: 0.85pt + blue_s)
  content((2.75, 4.92), [弹性权重固化 EWC])
  card(draw, (0.30, 2.85), (5.20, 4.35), small[费舍尔信息 $F_i$ 测刚度\ 二次惩罚锚定敏感权重], bg: blue_f, c: blue_s)
  card(draw, (0.30, 0.55), (5.20, 2.45), small[仅稀疏参数存旧锚点\ 零样本缓存连续适应], bg: white, c: blue_s)

  // 路线 2：潜在特征回放
  rect((6.0, 0.2), (11.5, 5.4), radius: 0.16, fill: grey_f, stroke: 0.85pt + orange_s)
  content((8.75, 4.92), [冻结交界潜在回放])
  card(draw, (6.30, 2.85), (11.20, 4.35), small[冻结交界截取深层特征\ 存数百字节 INT8 张量], bg: orange_f, c: orange_s)
  card(draw, (6.30, 0.55), (11.20, 2.45), small[免存原始图与重复前向\ 校准类别增量边界], bg: white, c: orange_s)

  // 路线 3：参数隔离轻量分支
  rect((12.0, 0.2), (17.5, 5.4), radius: 0.16, fill: grey_f, stroke: 0.85pt + green_s)
  content((14.75, 4.92), [参数隔离轻量分支])
  card(draw, (12.30, 2.85), (17.20, 4.35), small[共享 Flash 冻结主干\ 按工况挂载稀疏补丁], bg: green_f, c: green_s)
  card(draw, (12.30, 0.55), (17.20, 2.45), small[单补丁仅占数十 KB\ 跨工况严格零遗忘], bg: white, c: green_s)
})
