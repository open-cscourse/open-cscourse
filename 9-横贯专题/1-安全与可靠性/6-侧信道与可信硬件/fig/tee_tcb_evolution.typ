// 可信执行环境三代架构演进、可信计算基范围与客观安全边界
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.0), (18.6, 8.1), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)

  rect((0.35, 2.0), (6.15, 7.75), radius: 0.12, fill: white, stroke: 0.75pt + blue)
  content((3.25, 7.3), anchor: "center", small(text(fill: blue)[进程飞地（SGX / TrustZone）]))
  boxnode(draw, (0.6, 5.5), (5.9, 6.85),
    small(text(fill: redc)[不可信：宿主机 OS / VMM]),
    bg: red_bg, c: redc)
  boxnode(draw, (0.6, 3.85), (5.9, 5.2),
    small(text(fill: green)[TCB：飞地代码\ MEE 加密 + 默克尔树]),
    bg: green_bg, c: green)
  boxnode(draw, (0.6, 2.25), (5.9, 3.55),
    small[TCB 极小；需重构拆分\ 跨界系统调用开销高],
    bg: slate_bg, c: slate)

  rect((6.4, 2.0), (12.2, 7.75), radius: 0.12, fill: white, stroke: 0.75pt + accent)
  content((9.3, 7.3), anchor: "center", small(text(fill: accent)[机密虚机（SEV-SNP / TDX）]))
  boxnode(draw, (6.65, 5.5), (11.95, 6.85),
    small(text(fill: redc)[不可信：宿主机 / VMM]),
    bg: red_bg, c: redc)
  boxnode(draw, (6.65, 3.85), (11.95, 5.2),
    small(text(fill: green)[TCB：客户机 OS + 应用\ 专属加密 + RMP 防重映射]),
    bg: green_bg, c: green)
  boxnode(draw, (6.65, 2.25), (11.95, 3.55),
    small[免改代码承接完整镜像\ 客户机内核计入 TCB],
    bg: slate_bg, c: slate)

  rect((12.45, 2.0), (18.25, 7.75), radius: 0.12, fill: white, stroke: 0.75pt + green)
  content((15.35, 7.3), anchor: "center", small(text(fill: green)[机密加速器（机密 GPU）]))
  boxnode(draw, (12.7, 5.5), (18.0, 6.85),
    small(text(fill: redc)[不可信：宿主驱动 / PCIe]),
    bg: red_bg, c: redc)
  boxnode(draw, (12.7, 3.85), (18.0, 5.2),
    small(text(fill: green)[TCB：机密 CPU + GPU 显存\ 双向证明，禁宿主 DMA]),
    bg: green_bg, c: green)
  boxnode(draw, (12.7, 2.25), (18.0, 3.55),
    small[PCIe / NVLink 硬件 AEAD\ 护模型权重与提示词],
    bg: slate_bg, c: slate)

  boxnode(draw, (0.35, 0.35), (18.25, 1.65),
    small(text(fill: orange)[TEE 边界：不消代码漏洞；仍受缺页受控信道与缓存侧信道威胁；不保可用性]),
    bg: orange_bg, c: orange)
})
