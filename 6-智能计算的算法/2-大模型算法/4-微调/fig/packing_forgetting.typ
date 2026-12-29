// 图 2：序列打包归一化偏差与全参数微调显存及遗忘壁垒
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：序列打包归一化偏差
  rect((0, 0), (8.6, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + slate_s)
  content((4.3, 5.72), anchor: "center", small[序列打包的长短梯度失衡])

  box_node(draw, (0.35, 4.25), (8.25, 5.30),
    tiny[拼接 1 条 2000 词元长文与 10 条 20 词元短调用],
    fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)

  box_node(draw, (0.35, 2.05), (4.15, 3.90),
    tiny[词元级平均 $cal(L)_"tok"$ \ 长文占 90.9% 权重 \ 短调用梯度被稀释],
    fill_c: orange_f, stroke_c: orange_s, w: 0.75pt)

  box_node(draw, (4.45, 2.05), (8.25, 3.90),
    tiny[样本级平均 $cal(L)_"seq"$ \ 长文单词元仅 1% \ 跨卡梯度方差大],
    fill_c: orange_f, stroke_c: orange_s, w: 0.75pt)

  box_node(draw, (0.35, 0.35), (8.25, 1.70),
    tiny[期望有效词元常数或幂次 $n_m^(-gamma)$ 折中归一化],
    fill_c: green_f, stroke_c: green_s, w: 0.75pt)

  // 右栏：全参数微调的双重壁垒
  rect((9.0, 0), (17.6, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + slate_s)
  content((13.3, 5.72), anchor: "center", small[全参微调的显存与遗忘壁垒])

  box_node(draw, (9.35, 3.35), (17.25, 5.30),
    tiny[70B 静态显存高达 1120 GB \ 每参数 16 B（权重梯度 4 B 加 AdamW 12 B）],
    fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)

  box_node(draw, (9.35, 0.35), (17.25, 2.95),
    tiny[窄域小样本引发灾难性遗忘 \ 全参数剧烈位移扭曲共享流形 \ 通用常识与推理能力显著退化],
    fill_c: orange_f, stroke_c: orange_s, w: 0.75pt)
})
