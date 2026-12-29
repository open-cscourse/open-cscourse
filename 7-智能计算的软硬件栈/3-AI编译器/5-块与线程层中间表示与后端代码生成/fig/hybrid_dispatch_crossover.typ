// 7.3.5 厂商算子库分派与编译器全融合代码生成的定量临界对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上泳道：厂商库 + 独立尾声
  card(draw, (0.0, 2.55), (5.0, 4.25),
    [厂商精调矩阵库\ #small[cuBLAS / CANN（85% 效率）]],
    tone: "blue")
  card(draw, (5.8, 2.55), (10.8, 4.25),
    [中间结果显存往返\ #small[写回并重读 `M×N` 张量]],
    tone: "orange")
  card(draw, (11.6, 2.55), (17.2, 4.25),
    [大归约维 `K = 4096` 胜出\ #small[总耗时 561.8 us（全融合 652.81 us）]],
    tone: "blue")

  line((5.0, 3.4), (5.8, 3.4), stroke: 0.85pt + c_orange, mark: arrow(c_orange))
  line((10.8, 3.4), (11.6, 3.4), stroke: 0.85pt + c_blue, mark: arrow(c_blue))

  // 下泳道：编译器全融合代码生成
  card(draw, (0.0, 0.2), (10.8, 1.9),
    [编译器块级全融合核函数（68% 算力效率，单次启动）\ #small[累加器驻留片上寄存器原地完成尾声，零中间显存读写]],
    tone: "green")
  card(draw, (11.6, 0.2), (17.2, 1.9),
    [窄归约维 `K = 64` 胜出\ #small[总耗时 22.3 us（厂商库 60.86 us）]],
    tone: "green")

  line((10.8, 1.05), (11.6, 1.05), stroke: 0.85pt + c_green, mark: arrow(c_green))
})
