// 8.3.2 PB 级预训练语料三阶段分布式执行架构
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 阶段一
  rect((0.0, 5.9), (17.6, 8.65), radius: 0.16, fill: blue-f, stroke: 0.85pt + blue-s)
  content((8.8, 8.2), title-txt(blue-s)[阶段一 无状态流式融合（窄依赖，CPU 密集）])
  rbox(draw, (0.4, 6.25), (8.55, 7.65), [WARC 解压、DOM 抽取与过滤\ 进程内融合，零落盘与零通信], fill: white, stroke-col: blue-s)
  rbox(draw, (9.05, 6.25), (17.2, 7.65), [共享内存复用分类器权重\ 同步提取 MinHash 签名], fill: white, stroke-col: blue-s)

  line((8.8, 5.9), (8.8, 5.35), stroke: 0.95pt + orange-s, mark: arr(orange-s))

  // 阶段二
  rect((0.0, 2.95), (17.6, 5.35), radius: 0.16, fill: orange-f, stroke: 0.85pt + orange-s)
  content((8.8, 4.92), title-txt(orange-s)[阶段二 全局混洗去重（宽依赖 Shuffle 密集）])
  rbox(draw, (0.4, 3.25), (8.55, 4.45), [索引正文分离，仅传 24 B 键\ `(band_id, band_hash) -> doc_id`], fill: white, stroke-col: orange-s)
  rbox(draw, (9.05, 3.25), (17.2, 4.45), [预归约并仅驻留 `min_doc_id`\ 星形连边封顶热桶内存 $O(1)$], fill: white, stroke-col: orange-s)

  line((8.8, 2.95), (8.8, 2.4), stroke: 0.95pt + green-s, mark: arr(green-s))

  // 阶段三
  rect((0.0, 0.0), (17.6, 2.4), radius: 0.16, fill: green-f, stroke: 0.85pt + green-s)
  content((8.8, 1.97), title-txt(green-s)[阶段三 列式落盘与预分词（顺序 I/O 密集）])
  rbox(draw, (0.4, 0.3), (8.55, 1.5), [Parquet 分片保存元数据\ 秒级阈值重切与重配比], fill: white, stroke-col: green-s)
  rbox(draw, (9.05, 0.3), (17.2, 1.5), [两级确定性打乱与 BPE 打包\ `mmap` 供数并登记血缘], fill: white, stroke-col: green-s)
})
