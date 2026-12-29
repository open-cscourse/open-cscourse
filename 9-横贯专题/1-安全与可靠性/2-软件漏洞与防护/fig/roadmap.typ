// 9.1.2 软件漏洞与防护开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.20
  let gap = 0.65
  let W = 3 * bw + 2 * gap  // 13.90 cm

  unit(draw, (0, 5.20), (W, 6.22),
    align(center)[*问题起点（承接 9.1.1 信任边界与威胁模型，调用 2.1.1、2.3.3、3.3.4、4.1.8 与 4.1.10）*\
      #small[外部不可信输入穿过边界后，细微的边界、转换与时序缺陷如何令普通数据篡改控制元数据并劫持进程行为]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.20), (bw / 2, 4.55), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、内存破坏同源机理], [*缓冲区溢出与代码注入*],
      [数据数组与控制元数据混放 \ 栈低向增长与返回地址覆盖 \ 堆溢出、释放后重用与虚表 \ 整数转换绕检与格式化串写]),
    (1 * (bw + gap), [二、纵深缓解与代码复用], [*内存攻击防护与返回导向*],
      [栈金丝雀哨兵校验连续覆盖 \ 写异或执行页表位禁栈取指 \ 返回导向编程小配件链复用 \ 地址随机化熵与控制流完整]),
    (2 * (bw + gap), [三、操作系统与接口层], [*路径、竞态与残留数据*],
      [路径遍历逃逸与跨通道注入 \ 检查与使用竞态及句柄绑定 \ 栈堆填充洞与云盘残留泄露 \ 死存储优化陷阱与显式清零]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.30), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.82), (x + bw, 4.04),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([攻防\ 升级], [跨层\ 延伸])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.93), (x_to - 0.04, 2.93), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.42), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.82), (x_last, 1.20), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.16, 1.51), anchor: "east", tiny[外延至隔离、验证与提示防护])

  unit(draw, (0, 0.10), (W, 1.16),
    align(center)[*衔接 9.1.3 隔离沙箱、9.1.9 自动化漏洞查找与 9.1.10 大模型提示注入*\
      #small[单进程缓解机制需结合特权分离沙箱限制爆炸半径，辅以模糊测试消毒器及跨通道权限外置构筑纵深防线]],
    bg: safe.lighten(92%), c: safe, w: 0.85pt)
})
