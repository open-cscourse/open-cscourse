// 9.1.6 硅片物理安全原语（SRAM PUF 与硬件 TRNG）及存储介质数据残留与密码学擦除原理图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.00

  // 左半部 硅片物理安全原语
  rect((0, 0.08), (6.85, 6.72), radius: 0.12, fill: ok.lighten(95%), stroke: 0.8pt + ok)
  content((3.42, 6.44), anchor: "center", small(text(fill: ok)[*硅片物理制造涨落与热噪声安全原语*]))

  unit(draw, (0.24, 4.78), (3.28, 6.14),
    tiny[*6T-SRAM 工艺涨落*\ 掺杂波动致阈值失配\ 上电亚稳态倾向 0 或 1\ 形成不可克隆物理指纹],
    bg: white, c: ok)
  unit(draw, (3.56, 4.78), (6.60, 6.14),
    tiny[*公开纠错辅助数据 W*\ 注册 `W = ECC(S) ^ R`\ 不泄露明文种子信息\ 可存放在普通外部闪存],
    bg: accent.lighten(90%), c: accent)

  line((1.76, 4.78), (2.52, 4.30), stroke: 0.8pt + ink, mark: arrow(ink))
  line((5.08, 4.78), (4.32, 4.30), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (0.24, 2.86), (6.60, 4.30),
    tiny[*模糊提取器（Fuzzy Extractor）上电还原根密钥*\ 采样带漂移响应 `R'` 计算 `R' ^ W` 经纠错码剥离热噪声\ 哈希导出 256 位根密钥，断电后芯片内零密钥持久化存盘],
    bg: ok.lighten(86%), c: ok, w: 0.85pt)

  unit(draw, (0.24, 0.28), (6.60, 2.54),
    align(center)[#small(text(fill: accent)[*硬件真随机数发生器（Hardware TRNG）*])\ #v(3pt)
      #tiny[热噪声或振荡器相位抖动物理熵源 → 在线健康自检\
        → 密码学熵压缩调理 → 持续播种确定性生成器 `CSPRNG`\
        为密钥生成、会话协商与证明 `Nonce` 提供真随机熵]],
    bg: white, c: accent)

  // 右半部 存储器件数据残留与密码学擦除
  rect((7.15, 0.08), (W, 6.72), radius: 0.12, fill: warn.lighten(95%), stroke: 0.8pt + warn)
  content((10.57, 6.44), anchor: "center", small(text(fill: warn)[*存储介质物理数据残留与密码学擦除*]))

  unit(draw, (7.39, 4.66), (13.76, 6.14),
    tiny[*DRAM 断电电容电荷残留与冷启动攻击*\ 常温断电维持数秒，制冷至零下 50 度可维持数分钟\ 拔插内存或热重启转储即可从残留位图搜出主密钥],
    bg: white, c: warn)

  unit(draw, (7.39, 2.58), (13.76, 4.36),
    tiny[*NAND 闪存异地更新（FTL）致普通覆写失效*\ 覆写 `LBA 42` 全零仅写入新物理页 `P1` 并改逻辑映射\ 旧物理页 `P0` 仍留原始明文待回收，拆焊芯片即可直读],
    bg: gold.lighten(90%), c: gold)

  line((10.57, 2.58), (10.57, 2.12), stroke: 0.85pt + ok, mark: arrow(ok))

  unit(draw, (7.39, 0.28), (13.76, 2.10),
    align(center)[#small(text(fill: ok)[*自加密固态盘（SED）密码学擦除*])\ #v(2pt)
      #tiny[全盘写入均经硬件用 256 位主密钥 `MEK` 实时加密落盘\
        销毁时瞬间清零 32B 主密钥，全部残留密文永久不可还原]],
    bg: ok.lighten(88%), c: ok, w: 0.85pt)
})
