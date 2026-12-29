// 9.1.6 硬件信任根、度量启动 TPM PCR 扩展、远程证明与可信执行环境收缩 TCB 架构图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.00

  // 左半部 硬件信任根 -> 启动信任链 -> 远程证明
  rect((0, 0.08), (6.80, 7.04), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink)
  content((3.40, 6.76), anchor: "center", small(text(fill: accent)[*硬件信任根、度量启动链与远程证明*]))

  unit(draw, (0.24, 5.26), (4.12, 6.46),
    tiny[*芯片硬件信任根*\ Boot ROM 固化首级验签\ eFuse 烧录根公钥与密钥],
    bg: ok.lighten(88%), c: ok)

  unit(draw, (4.38, 3.68), (6.56, 6.46),
    tiny[*TPM 安全芯片*\ `PCR` 寄存器\ 复位初始化全零\ 仅许单向扩展\ `PCR'=H(PCR`\ ` ||H(code))`\ 禁软件直接覆写],
    bg: gold.lighten(88%), c: gold)

  unit(draw, (0.24, 3.68), (4.12, 4.92),
    tiny[*安全启动与度量启动*\ 安全启动验签阻断非法镜像\ 度量启动将各级哈希链入 PCR],
    bg: accent.lighten(90%), c: accent)

  line((2.18, 5.26), (2.18, 4.92), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.12, 5.86), (4.38, 5.86), stroke: 0.75pt + gold, mark: arrow(gold))
  line((4.12, 4.30), (4.38, 4.30), stroke: 0.75pt + gold, mark: arrow(gold))

  unit(draw, (0.24, 1.98), (6.56, 3.30),
    tiny[*硬件证明凭据生成（Attestation Quote）*\ 芯片证明私钥签名 `(PCR 摘要 || 飞地度量 || Nonce)`\ 私钥受硅片保护且经厂商证书背书，宿主机软件不可读],
    bg: white, c: accent)
  line((3.40, 3.68), (3.40, 3.30), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (0.24, 0.28), (6.56, 1.54),
    tiny[*远端用户验证者（Remote Verifier）*\ 发新鲜随机 `Nonce` 防历史重放并校验签名与预期哈希\ 确认真实芯片运行预期代码后经加密通道注入业务密钥],
    bg: ok.lighten(90%), c: ok)
  line((2.40, 1.54), (2.40, 1.98), stroke: 0.8pt + ok, mark: arrow(ok))
  content((1.45, 1.76), anchor: "center", tiny(text(fill: ok)[发 `Nonce`]))
  line((4.40, 1.98), (4.40, 1.54), stroke: 0.8pt + accent, mark: arrow(accent))
  content((5.40, 1.76), anchor: "center", tiny(text(fill: accent)[回签名凭据]))

  // 右半部 三代云端隔离形态的可信计算基（TCB）对比
  rect((7.10, 0.08), (W, 7.04), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink)
  content((10.55, 6.76), anchor: "center", small(text(fill: warn)[*云端可信执行环境（TEE）收缩 TCB 演进*]))

  unit(draw, (7.34, 5.44), (13.76, 6.46),
    tiny[*传统云虚拟化（庞大 TCB）*\ 宿主机内核、监控器与机房管理员可直读明文内存],
    bg: warn.lighten(88%), c: warn)

  unit(draw, (7.34, 4.24), (13.76, 5.26),
    tiny[*进程级用户态飞地（如 Intel SGX，最小 TCB）*\ 仅信芯片与飞地并校验内存树，系统调用跨越开销高],
    bg: ok.lighten(88%), c: ok)

  unit(draw, (7.34, 3.04), (13.76, 4.06),
    tiny[*机密虚拟机与机密 GPU（SEV-SNP / TDX + H100 CC）*\ 硬件密钥加密内存配 PCIe AEAD，无缝托管大模型],
    bg: accent.lighten(88%), c: accent)

  unit(draw, (7.34, 0.28), (13.76, 2.84),
    align(center)[#small(text(fill: warn)[*TEE 硬件隔离的三大客观安全边界*])\ #v(3pt)
      #tiny[① *不消除内部漏洞*  飞地内缓冲区溢出(9.1.2)仍可被劫持\
        ② *受控与侧信道*  宿主机仍掌控缺页中断轨迹与缓存计时\
        ③ *不保证可用性*  不可信机房随时可断电丢包或剥夺调度]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)
})
