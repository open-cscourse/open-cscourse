// 6.3.4 一次训练全能网络（Once-for-All）的渐进式收缩训练与权重切片共享。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.55
  let W = 4 * bw + 3 * gap  // 14.13 cm

  let stages = (
    (0 * (bw + gap), [阶段一], [*训练完整最大超网*],
      [固定最大深度 $D = 4$ \ 最大卷积核 $7 times 7$ \ 最大通道扩展比 $6$ \ 收敛后充当蒸馏教师]),
    (1 * (bw + gap), [阶段二], [*解锁弹性卷积核*],
      [截取 $7 times 7$ 中心权块 \ 乘可学习线性变换阵 \ 映射出 $5 times 5$ 与 $3 times 3$ \ 大小核协同共享参数]),
    (2 * (bw + gap), [阶段三], [*解锁弹性阶段深度*],
      [每阶段取前 $d$ 个残差块 \ 直接跳过尾部冗余层 \ 支持 $d in {2, 3, 4}$ \ 浅网与深网交替受训]),
    (3 * (bw + gap), [阶段四], [*解锁弹性通道宽度*],
      [按权重 $L_1$ 范数排序 \ 高重要度通道排在前列 \ 窄网截取前 $c$ 个通道 \ 抑制大小子网梯度冲突]),
  )

  for (sx, stag, stitle, sbody) in stages {
    content((sx + bw / 2, 4.95), anchor: "center", tiny(text(fill: accent)[*#stag*]))
    unit(draw, (sx, 2.25), (sx + bw, 4.70),
      align(center)[#text(fill: accent)[#stitle] \ #v(4pt) #tiny(sbody)],
      new: true, w: 0.9pt)
  }

  for i in range(3) {
    let xf = (i + 1) * bw + i * gap
    let xt = (i + 1) * (bw + gap)
    line((xf + 0.03, 3.48), (xt - 0.03, 3.48), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((xf + xt) / 2, 3.88), anchor: "center", tiny(text(fill: accent)[收缩]))
  }

  // 顶部教师知识蒸馏引导线
  line((bw / 2, 5.20), (bw / 2, 5.55), (W - bw / 2, 5.55), (W - bw / 2, 5.15),
    stroke: 0.8pt + warn, mark: arrow(warn))
  content((W / 2, 5.75), anchor: "center",
    tiny(text(fill: warn)[最大全网软标签在线知识蒸馏（承接 6.3.2），全程托底小规模子网收敛精度]))

  // 底部一次训练多硬件免重训抽取
  line((W / 2, 2.25), (W / 2, 1.55), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  unit(draw, (0.0, 0.15), (W, 1.50),
    align(center)[#text(fill: ok_col)[*训练与搜索彻底解耦，一次超网训练覆盖逾 $10^(19)$ 种子网规格*]\
      #tiny[面向云端 GPU 抽取宽通道大核子网，面向手机处理器抽取中等深度子网，面向微控制器抽取窄通道低内存子网，零重训直接部署]],
    bg: ok_col.lighten(91%), c: ok_col, w: 0.85pt)
})
