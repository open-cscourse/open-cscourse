#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  box_node(draw, (0.2, 4.3), (4.2, 6.0),
    tiny[UTF-8 基础字节流 \ 256 单字节零未知符 \ `l` `o` `w` `e` `r`], bg: white)
  line((4.2, 5.15), (4.9, 5.15), stroke: 0.8pt + accent, mark: arrow(accent))

  box_node(draw, (4.9, 4.3), (9.6, 6.0),
    tiny[BPE 迭代合并高频对 \ `l`+`o` $->$ `lo` $->$ `low` \ 扩充至词表规模 $|V|$], hi: true)
  line((9.6, 5.15), (10.3, 5.15), stroke: 0.8pt + accent, mark: arrow(accent))

  box_node(draw, (10.3, 4.3), (14.6, 6.0),
    tiny[输入词嵌入查表 \ $E_"in" in RR^(|V| times d_"model")$ \ 映射为连续隐向量], hi: true)
  line((14.6, 5.15), (16.2, 5.15), (16.2, 3.55), stroke: 0.8pt + ink, mark: arrow(ink))
  box_node(draw, (14.8, 2.55), (17.6, 3.55), tiny[$L$ 层因果 \ 解码器骨干], bg: white)

  line((12.45, 4.3), (12.45, 2.1), stroke: (paint: ok_col, thickness: 0.8pt, dash: "dashed"))
  content((12.25, 3.2), anchor: "east", tiny(text(fill: ok_col)[可共享权重或独立占 $2 |V| d_"model"$]))

  line((16.2, 2.55), (16.2, 1.25), (14.6, 1.25), stroke: 0.8pt + ink, mark: arrow(ink))
  box_node(draw, (10.3, 0.4), (14.6, 2.1),
    tiny[输出头线性投影 \ $z = h_t W_"head" in RR^(|V|)$ \ 全词表对数几率], bg: white)
  line((10.3, 1.25), (9.6, 1.25), stroke: 0.8pt + accent, mark: arrow(accent))

  box_node(draw, (4.9, 0.4), (9.6, 2.1),
    tiny[温度缩放 $z slash tau$ 与核截断 \ 降序累加概率达阈值 $p$ \ 裁除长尾噪声候选], hi: true)
  line((4.9, 1.25), (4.2, 1.25), stroke: 0.8pt + accent, mark: arrow(accent))

  box_node(draw, (0.2, 0.4), (4.2, 2.1),
    tiny[重归一化随机抽样 \ 采样新词元 $x_(t+1)$ \ 追加前缀继续生成], ok: true)
})
