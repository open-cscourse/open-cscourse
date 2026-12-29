#import "common.typ": *

#show: fig_page

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 上半部：XGrammar 词表静态拆分与位掩码合成
  rect((0, 3.6), (16.8, 6.5), radius: 4pt, fill: panel, stroke: 0.7pt + border)
  content((0.3, 6.08), anchor: "west", text(size: 8.5pt, fill: ink)[词表静态分类预编译（128K+ 词元切分为快查缓存与极少量动态词元）])

  rect((0.35, 4.8), (9.15, 5.6), radius: 3pt, fill: accent_light, stroke: 0.7pt + accent)
  content((4.75, 5.2), text(size: 8pt, fill: accent)[逾 99% 上下文无关词元：凭栈顶离线查位图])

  rect((0.35, 3.85), (9.15, 4.55), radius: 3pt, fill: bad_light, stroke: 0.7pt + bad)
  content((4.75, 4.2), text(size: 8pt, fill: bad)[不足 1% 上下文相关词元：运行时按栈判定])

  rect((10.2, 4.25), (16.45, 5.35), radius: 3pt, fill: white, stroke: 0.8pt + ink)
  content((13.32, 4.98), text(size: 8pt, fill: ink)[合成 32 位打包词元位掩码])
  content((13.32, 4.52), text(size: 7.5pt, fill: muted)[非法词元对数几率置为 $-infinity$])

  line((9.15, 5.2), (10.2, 4.95), stroke: 0.7pt + accent, mark: (end: ">", size: 0.12))
  line((9.15, 4.2), (10.2, 4.65), stroke: 0.7pt + bad, mark: (end: ">", size: 0.12))

  // 下半部：CPU 与 GPU 异步流水线重叠
  rect((0, 0.2), (16.8, 3.1), radius: 4pt, fill: white, stroke: 0.7pt + border)
  content((0.3, 2.68), anchor: "west", text(size: 8.5pt, fill: ink)[主机掩码生成与设备模型前向异步重叠时间线])

  content((0.3, 1.9), anchor: "west", text(size: 8pt, fill: muted)[主机 CPU])
  rect((2.3, 1.6), (9.8, 2.2), radius: 2.5pt, fill: accent_light, stroke: 0.7pt + accent)
  content((6.05, 1.9), text(size: 8pt, fill: accent)[推进自动机并合成第 $t$ 步位掩码（微秒级）])

  content((0.3, 0.95), anchor: "west", text(size: 8pt, fill: muted)[设备 GPU])
  rect((2.3, 0.65), (11.8, 1.25), radius: 2.5pt, fill: accent, stroke: none)
  content((7.05, 0.95), text(size: 8pt, fill: white)[执行第 $t$ 步 Transformer 前向计算（约数毫秒）])

  rect((12.3, 0.65), (16.45, 1.25), radius: 2.5pt, fill: good_light, stroke: 0.8pt + good)
  content((14.38, 0.95), text(size: 8pt, fill: good)[掩码就地覆写 + 采样])

  line((9.8, 1.9), (13.1, 1.25), stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"), mark: (end: ">", size: 0.12))
  line((11.8, 0.95), (12.3, 0.95), stroke: 0.7pt + ink, mark: (end: ">", size: 0.12))
})
