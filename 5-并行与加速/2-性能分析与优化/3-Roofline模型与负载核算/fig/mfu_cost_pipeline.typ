// 5.2.3 MFU 与 HFU 口径辨析及大模型预训练端到端卡时、能耗与成本核算流向图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.92

  // 上半部: 单卡峰值算力拆解条形图 (以 H100 BF16 峰值 989 TFLOP/s = 100% 为基准)
  content((0, 5.95), anchor: "west", small[*单卡标称峰值算力拆解与 MFU、HFU 口径对比（以 H100 SXM 半精度峰值 989 TFLOP/s 为基准）*])

  let bw_mfu = 5.12    // 示意框宽 (标注 40.0%)
  let bw_rec = 2.65    // 示意框宽 (标注 13.3%)
  let bw_idl = 6.15    // 示意框宽 (标注 46.7%，总宽 13.92 cm)

  unit(draw, (0.0, 4.46), (bw_mfu, 5.56),
    align(center)[#text(fill: okcol)[*模型有效运算 MFU = 40.0%*] \
      #tiny[算法必需最小运算 $6 N D_"step"$（395.6 TFLOP/s）]],
    bg: okcol.lighten(90%), c: okcol, w: 0.85pt)

  unit(draw, (bw_mfu, 4.46), (bw_mfu + bw_rec, 5.56),
    align(center)[#text(fill: gold)[*重计算 13.3%*] \
      #tiny[额外前向 $2 N D_"step"$]],
    bg: gold.lighten(90%), c: gold, w: 0.85pt)

  unit(draw, (bw_mfu + bw_rec, 4.46), (W, 5.56),
    align(center)[#text(fill: warn)[*未兑现峰值裕度 46.7%（461.5 TFLOP/s）*] \
      #tiny[带宽受限算子、集合通信暴露、流水线气泡与启动间隙]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  // HFU 跨度标注线
  line((0.0, 4.18), (bw_mfu + bw_rec, 4.18), stroke: 0.9pt + accent)
  line((0.0, 4.18), (0.0, 4.35), stroke: 0.9pt + accent)
  line((bw_mfu + bw_rec, 4.18), (bw_mfu + bw_rec, 4.35), stroke: 0.9pt + accent)
  content((0.0, 3.88), anchor: "west",
    tiny(text(fill: accent)[*硬件利用率 HFU = 53.3%*（含重算 $8 N D_"step"$，无谓重算会虚高 HFU 却拖慢训练）]))

  content((W, 3.88), anchor: "east",
    tiny[跨框架对比真实吞吐须用 *MFU*])

  // 下半部: 700 亿参数 x 15 万亿词元端到端成本核算五步流水线
  // 5 boxes * 2.504 cm + 4 gaps * 0.35 cm = 12.52 + 1.40 = 13.92 cm
  let sw = 2.504
  let sg = 0.35
  let steps = (
    (0, [一、总运算量], [$N = 700$ 亿参数 \ $D = 15$ 万亿词元 \ $C = 6 N D$ \ $6.30 times 10^24$ FLOP], accent),
    (1, [二、单卡实得], [峰值 $989$ TFLOP/s \ 实测 $"MFU" = 40%$ \ 单卡有效推进速率 \ $395.6$ TFLOP/s], okcol),
    (2, [三、总加速卡时], [$C \/ (3600 P_"eff")$ \ 需 $4.42 times 10^6$ 卡时 \ 提至 $"MFU" = 50%$ \ 立省 $88.5$ 万卡时], gold),
    (3, [四、集群周期], [投入 $8192$ 张 H100 \ 计入并行通信效率 \ 连续满载墙钟工期 \ 约 $22.5$ 天完成], purple),
    (4, [五、电能与资金], [整机分摊 $1.05$ kW \ 乘 $"PUE" = 1.25$ 耗电 \ 约 $5.81$ GWh 工业电 \ 租金约 $1106$ 万美元], warn),
  )

  for (idx, title, body_txt, col) in steps {
    let x = idx * (sw + sg)
    unit(draw, (x, 0.18), (x + sw, 3.24),
      align(center)[#text(fill: col)[*#title*] \ #v(3pt) #tiny(body_txt)],
      bg: col.lighten(92%), c: col, w: 0.85pt)
    if idx < 4 {
      let xa = x + sw + 0.03
      let xb = (idx + 1) * (sw + sg) - 0.03
      line((xa, 1.71), (xb, 1.71), stroke: 0.85pt + ink, mark: arrow(ink))
    }
  }
})
