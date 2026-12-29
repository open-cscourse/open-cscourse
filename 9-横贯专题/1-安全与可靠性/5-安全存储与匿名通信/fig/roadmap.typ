// 9.1.5 安全存储与匿名通信开篇逻辑结构导图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.25
  let gap = 0.60
  let W = 3 * bw + 2 * gap  // 13.95 cm

  unit(draw, (0, 5.30), (W, 6.32),
    align(center)[*高阶信任收缩（承接 9.1.4 对称 AEAD、密码学哈希与数字签名原语）*\
      #small[远端云存储本身可能篡改或回滚历史，端到端加密虽隐藏报文内容却向沿途观察者暴露通信元数据]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.30), (bw / 2, 4.66), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、极小状态核验大文件], [*哈希树与可验证存储*],
      [默克尔树叶与内部域分离 \ 对数级兄弟路径包含性证明 \ 只读追加日志与一致性证明]),
    (1 * (bw + gap), [二、抵御服务器历史欺骗], [*不可信服务器安全存储*],
      [客户端端到端加密与轮换 \ 回滚重放与分叉视图攻击 \ SUNDR 版本向量与分叉一致性]),
    (2 * (bw + gap), [三、隐藏元数据与抗封锁], [*匿名通信与抗审查发布*],
      [三跳洋葱路由与隐藏服务 \ 全域时序关联与混淆网络 \ 协议混淆与纠删分片发布]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.42), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.98), (x + bw, 4.16),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([历史\ 新鲜], [隐匿\ 踪迹])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 3.07), (x_to - 0.04, 3.07), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.52), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.98), (x_last, 1.38), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.68), anchor: "east", tiny[与共识、可信硬件及纠删容错闭环])

  unit(draw, (0, 0.08), (W, 1.34),
    align(center)[*跨章节软硬件机制协同*\
      #tiny[证书透明度与供应链审计(9.1.4)、线性一致性与拜占庭见证共识(4.3.3-4)\ 硬件可信单调计数器与 TEE(9.1.6)、纠删码抗毁分片容错(9.1.8)]],
    new: false, w: 0.85pt)
})
