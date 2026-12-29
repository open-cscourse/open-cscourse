#import "common.typ": *
#show: fig_page

#canvas(length: 0.78cm, {
  import draw: *

  // Stage 1: Prefix-clustered bucketing
  cbox(draw, (0.0, 1.55), (3.5, 4.95), gry_s, gry_f, [
    *前缀聚簇分桶*\
    #text(size: 7.4pt)[共享长提示\ 打包派发]
  ])

  line((3.5, 3.25), (4.2, 3.25), stroke: 1.0pt + blue_s, mark: arr(blue_s))

  // Stage 2: Offline GPU batch inference cluster
  rect((4.25, 0.75), (9.25, 5.75), radius: 0.16, fill: blue_f, stroke: 1.0pt + blue_s)
  content((6.75, 5.25), text(size: 8.1pt, weight: "bold", fill: blue_s)[离线 GPU 批推理集群])

  cbox(draw, (4.55, 3.30), (8.95, 4.70), blue_s, white, [
    *前缀键值缓存共享*\
    #text(size: 7.4pt)[单次预填充，零拷贝复用]
  ])
  cbox(draw, (4.55, 1.25), (8.95, 2.80), blue_s, white, [
    *大并发连续批解码*\
    #text(size: 7.4pt)[$B >= 256$ 抬升算术强度]
  ])

  line((9.25, 3.25), (9.95, 3.25), stroke: 1.0pt + org_s, mark: arr(org_s))

  // Stage 3: Persistent async queue
  cbox(draw, (10.0, 1.55), (12.8, 4.95), org_s, org_f, [
    *异步消息队列*\
    #text(size: 7.4pt)[持久化缓冲\ 消除 GPU 空等]
  ])

  line((12.8, 3.25), (13.5, 3.25), stroke: 1.0pt + grn_s, mark: arr(grn_s))

  // Stage 4: Thousand-core isolated CPU sandbox pool
  rect((13.55, 0.75), (17.75, 5.75), radius: 0.16, fill: grn_f, stroke: 1.0pt + grn_s)
  content((15.65, 5.25), text(size: 8.1pt, weight: "bold", fill: grn_s)[千核 CPU 沙箱池])

  cbox(draw, (13.85, 3.30), (17.45, 4.70), grn_s, white, [
    #text(size: 7.4pt)[*命名空间禁网隔离*\ 只读挂载根文件系统]
  ])
  cbox(draw, (13.85, 1.25), (17.45, 2.80), grn_s, white, [
    #text(size: 7.4pt)[*cgroups 时空配额*\ seccomp 白名单过滤]
  ])
})
