#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 5.8), (3.4, 7.5), [
    GPU 显存池 \
    #small[HBM 活跃计算]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (0.0, 3.2), (3.4, 4.9), [
    CPU 主机内存 \
    #small[DRAM 卸载池]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (0.0, 0.6), (3.4, 2.3), [
    外部工具沙箱 \
    #small[容器与数据库]
  ], stroke_c: c_gry, fill_c: bg_gry)

  card(draw, (4.0, 5.8), (7.8, 7.5), [
    第 $t$ 轮解码调用 \
    #small[驻留 7.5 GiB 键值]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (8.2, 5.8), (13.2, 7.5), [
    释放显存服务其他请求 \
    #small[15 s 空窗期零显存空占]
  ], stroke_c: c_grn, fill_c: bg_grn)

  card(draw, (13.6, 5.8), (17.6, 7.5), [
    粘性路由命中第 $t+1$ 轮 \
    #small[仅预填充 680 新词元]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (7.8, 3.2), (13.6, 4.9), [
    PCIe 异步暂存历史键值页 \
    #small[换出与回填各约 150 ms]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (7.8, 0.6), (13.6, 2.3), [
    沙箱单测或慢查询执行 \
    #small[耗时 5 至 30 s 返回观察]
  ], stroke_c: c_gry, fill_c: bg_gry)

  line((7.2, 5.8), (8.2, 4.9), stroke: 1.0pt + c_org, mark: arrow(c_org))
  line((13.2, 4.9), (14.2, 5.8), stroke: 1.0pt + c_blue, mark: arrow(c_blue))
  line((6.2, 5.8), (6.2, 1.45), (7.8, 1.45), stroke: 0.9pt + c_gry, mark: arrow(c_gry))
  line((13.6, 1.45), (15.6, 1.45), (15.6, 5.8), stroke: 0.9pt + c_blue, mark: arrow(c_blue))

  line((4.0, 0.1), (17.6, 0.1), stroke: 0.8pt + c_gry, mark: arrow(c_gry))
  content((10.8, -0.35), small(text(fill: c_gry)[40 轮累计输入输出比 163:1，粘性路由前缀命中率达 96.1%]))
})
