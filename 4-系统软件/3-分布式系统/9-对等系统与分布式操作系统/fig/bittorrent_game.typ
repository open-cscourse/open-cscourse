#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (8.3, 6.8), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((4.15, 6.35), small[哈希校验与最稀缺优先选块])

  box-node(draw, (0.45, 4.75), (7.85, 5.80),
    [#tiny[分片 SHA-256 校验：防恶意块投毒]],
    fill-c: accent.lighten(90%), stroke-c: accent)

  box-node(draw, (0.45, 3.25), (2.75, 4.35),
    [#tiny[分片 2]\ #tiny[4 副本]],
    fill-c: white)

  box-node(draw, (3.00, 3.25), (5.30, 4.35),
    [#tiny[分片 3]\ #tiny[3 副本]],
    fill-c: white)

  box-node(draw, (5.55, 3.25), (7.85, 4.35),
    [#tiny[分片 4]\ #tiny[1 副本]],
    fill-c: amb.lighten(90%), stroke-c: amb)

  line((6.70, 3.25), (4.85, 2.00), stroke: 1.0pt + amb, mark: arrow(amb))

  box-node(draw, (0.45, 0.45), (7.85, 2.00),
    [#tiny[稳态优先拉取最稀缺分片 4]\ #tiny[防初种离线饿死，末段收尾消慢尾]],
    fill-c: okc.lighten(90%), stroke-c: okc)

  rect((8.9, 0.0), (17.5, 6.8), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((13.20, 6.35), small[一报还一报抗搭便车博弈])

  box-node(draw, (9.35, 4.75), (17.05, 5.80),
    [#tiny[每 10 秒按对端回传速率重排上传槽]],
    fill-c: white, stroke-c: ink)

  box-node(draw, (9.35, 3.30), (17.05, 4.35),
    [#tiny[速率前 4 名同伴 → 常规畅通供血]],
    fill-c: okc.lighten(90%), stroke-c: okc)

  box-node(draw, (9.35, 1.85), (17.05, 2.90),
    [#tiny[30 秒随机 1 槽 → 乐观畅通扶新]],
    fill-c: accent.lighten(90%), stroke-c: accent)

  box-node(draw, (9.35, 0.45), (17.05, 1.45),
    [#tiny[零上传搭便车点 → 阻塞上传通道]],
    fill-c: bad.lighten(92%), stroke-c: bad)
})
