// 9.1.1 四大里程碑攻击案例击穿不同系统抽象边界的技术机理剖析图
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 2x2 网格，单卡宽 6.75 cm，水平间距 0.45 cm，总宽 13.95 cm；单卡高 2.95 cm，垂直间距 0.40 cm

  let card(x0, y0, title, badge, b1, b2, b3, lesson, col) = {
    rect((x0, y0), (x0 + 6.75, y0 + 2.95), radius: 0.11, fill: col.lighten(96%), stroke: 0.85pt + col)
    content((x0 + 0.18, y0 + 2.63), anchor: "west", small(text(fill: col)[*#title*]))
    content((x0 + 6.57, y0 + 2.63), anchor: "east", tiny(text(fill: col)[#badge]))

    let w = 1.93
    let g = 0.30
    let sx = x0 + 0.18
    unit(draw, (sx, y0 + 0.96), (sx + w, y0 + 2.26), tiny(b1), bg: white, c: col)
    unit(draw, (sx + w + g, y0 + 0.96), (sx + 2 * w + g, y0 + 2.26), tiny(b2), bg: white, c: col)
    unit(draw, (sx + 2 * (w + g), y0 + 0.96), (sx + 3 * w + 2 * g, y0 + 2.26), tiny(b3), bg: col.lighten(88%), c: col)

    line((sx + w + 0.02, y0 + 1.61), (sx + w + g - 0.02, y0 + 1.61), stroke: 0.8pt + col, mark: arrow(col))
    line((sx + 2 * w + g + 0.02, y0 + 1.61), (sx + 2 * w + 2 * g - 0.02, y0 + 1.61), stroke: 0.8pt + col, mark: arrow(col))

    unit(draw, (x0 + 0.18, y0 + 0.16), (x0 + 6.57, y0 + 0.74),
      tiny[#lesson], bg: white, c: ink, w: 0.65pt)
  }

  // 左上 1988 莫里斯蠕虫
  card(0, 3.35,
    [1. 莫里斯蠕虫 (1988)], [击穿内存与口令边界],
    [`fingerd`\ 栈缓冲区溢出\ 覆写返回地址],
    [邮件调试后门\ 结合弱口令表\ 跨机横向突破],
    [无节制自复制\ 重复感染主机\ 瘫痪早期全网],
    [启示是隔离数据与控制流，清除出厂调试后门],
    warn)

  // 右上 2010 震网 Stuxnet
  card(7.20, 3.35,
    [2. 震网 Stuxnet (2010)], [击穿物理气隙与监控],
    [U 盘零日漏洞\ 摆渡潜入物理\ 隔离工业内网],
    [篡改 PLC 逻辑\ 剧烈变频损毁\ 离心机转子],
    [拦截监控通道\ 回放正常读数\ 麻痹值班人员],
    [启示是物理隔离可被摆渡穿透，须独立校验物理传感器],
    gold)

  // 左下 软件供应链投毒
  card(0, 0,
    [3. 供应链投毒 (2020/24)], [击穿编译与依赖信任],
    [渗透打包环境\ 或获取开源库\ 维护提交权限],
    [注入签名更新\ 或借混淆脚本\ 劫持 `sshd`],
    [下游自动升级\ 随合法依赖链\ 继承隐蔽后门],
    [启示是合法签名不代表无后门，须可复现编译与审计],
    accent)

  // 右下 Mirai 与反射放大 DDoS
  card(7.20, 0,
    [4. 反射放大 DDoS (2016)], [击穿设备口令与源校验],
    [扫描默认口令\ 控制海量终端\ 组成僵尸网络],
    [伪造目标源 IP\ 向开放服务器\ 发短查询报文],
    [数十倍响应流\ 汇聚涌向目标\ 耗尽链路带宽],
    [启示是禁绝出厂弱口令，部署源地址校验与反射限速],
    ink)
})
