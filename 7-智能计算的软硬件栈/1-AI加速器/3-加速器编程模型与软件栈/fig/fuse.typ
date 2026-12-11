// 算子融合：三个算子各起一个核函数时，中间结果要在片外走两个来回；融合成一个核函数以后，
// 一块输出算完就在便笺上做完激活与池化，只有小了四倍的结果出片。数据由 ../code/p5.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let down = (end: ">", fill: ink, scale: 0.5)
  // 左边：不融合
  content((0.1, 5.3), anchor: "west", small[三个算子三次启动])
  unit(draw, (0.1, 0.2), (5.6, 0.8), [片外主存])
  for (i, (name, note)) in (([卷积核函数], [读输入与权重，写 100352 字节的卷积结果]),
    ([激活核函数], [读 100352 字节，写 100352 字节]),
    ([池化核函数], [读 100352 字节，写 25088 字节])).enumerate() {
    let y = 1.5 + i * 1.2
    unit(draw, (0.1, y), (1.9, y + 0.7), name)
    content((2.0, y + 0.35), anchor: "west", text(size: 6pt, note))
    line((0.55, 0.8), (0.55, y), stroke: 0.6pt + ink, mark: down)
    line((1.45, y), (1.45, 0.8), stroke: 0.6pt + ink, mark: down)
  }
  content((0.1, 4.75), anchor: "west", text(size: 6.5pt)[
    片外访存 705024 字节，三次启动 6000 拍，一共 69084 拍])
  // 右边：融合
  let x = 7.0
  content((x, 5.3), anchor: "west", small[融合成一个核函数])
  unit(draw, (x, 0.2), (12.5, 0.8), [片外主存])
  rect((x, 1.5), (x + 5.5, 3.9), radius: 0.12, stroke: 0.9pt + accent, fill: accent.lighten(94%))
  content((x + 0.15, 3.75), anchor: "north-west", text(size: 6pt)[一个核函数，一块一块地做])
  for (i, name) in ([输出便笺上的\ 一块卷积结果], [原地做\ 整流线性激活], [池化成\ 小四倍的一块]).enumerate() {
    unit(draw, (x + 0.2 + i * 1.8, 1.9), (x + 1.7 + i * 1.8, 2.9), text(size: 6pt, name),
      new: true)
    if i < 2 {
      line((x + 1.7 + i * 1.8, 2.4), (x + 1.95 + i * 1.8, 2.4), stroke: 0.6pt + accent,
        mark: (end: ">", fill: accent, scale: 0.5))
    }
  }
  line((x + 0.5, 0.8), (x + 0.5, 1.5), stroke: 0.6pt + ink, mark: down)
  content((x + 0.6, 1.15), anchor: "west", text(size: 5.5pt)[输入与权重])
  line((x + 5.1, 1.5), (x + 5.1, 0.8), stroke: 0.6pt + ink, mark: down)
  content((x + 5.0, 1.15), anchor: "east", text(size: 5.5pt)[25088 字节的池化结果])
  content((x, 4.75), anchor: "west", text(size: 6.5pt)[
    片外访存 303616 字节，一次启动 2000 拍，一共 30532 拍])
  content((x, 4.35), anchor: "west", text(size: 6.5pt, fill: accent)[
    中间的 100352 字节两个来回全省掉了，时间少了 56%])
})
