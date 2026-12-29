// 9.1.3 认证、访问控制与隔离开篇逻辑结构导图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.25
  let gap = 0.60
  let W = 3 * bw + 2 * gap  // 13.95 cm

  unit(draw, (0, 5.32), (W, 6.36),
    align(center)[*承前启后定位（承接 4.1 特权级容器、9.1.1 信任边界与 9.1.2 解析器漏洞）*\
      #small[解析外部输入的模块随时可能失陷，安全架构须核验主体身份、收敛持证权限并隔离信息流]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.32), (bw / 2, 4.66), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、核验身份与授权模式], [*身份认证与访问控制*],
      [识别、认证与授权三阶段解耦 \ 加盐内存困难哈希与通行密钥 \ ACL 困惑代理人与能力凭证]),
    (1 * (bw + gap), [二、拆分单体与多层围栏], [*特权分离与沙箱*],
      [OpenSSH 与多进程浏览器架构 \ seccomp 系统调用与容器边界 \ 微虚拟机与 WebAssembly SFI]),
    (2 * (bw + gap), [三、全局策略与流向约束], [*强制访问控制与信息流*],
      [自主控制局限与 SELinux 类型强制 \ Bell-LaPadula 与 Biba 对偶安全格 \ 显式隐式污点流与无干扰性]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.42), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.98), (x + bw, 4.16),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([收缩\ 进程], [管控\ 流向])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 3.07), (x_to - 0.04, 3.07), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.52), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.98), (x_last, 1.38), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.68), anchor: "east", tiny[支撑后续密码协议、侧信道与智能体安全])

  unit(draw, (0, 0.08), (W, 1.34),
    align(center)[*衔接全书后续软硬件安全与人工智能系统边界*\
      #tiny[公钥签名原语(9.1.4)、微结构推测执行与隐蔽信道(9.1.6)、智能体外部工具最小权限沙箱(8.3.6 与 9.1.10)]],
    new: false, w: 0.85pt)
})
