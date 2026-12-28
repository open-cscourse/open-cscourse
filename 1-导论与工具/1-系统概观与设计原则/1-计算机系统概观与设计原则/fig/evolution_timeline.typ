// 从冯·诺依曼存储程序结构到登纳德缩放终结与异构 AI 加速器的演进脉络图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左侧：存储程序计算机核心闭环
  rect((0, 0.60), (5.20, 5.95), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((2.60, 5.58), anchor: "center", text(fill: accent)[*存储程序模型（1945 至今基石）*])

  unit(draw, (0.30, 3.35), (4.90, 5.18),
    tiny[*单一线性地址空间存储器*\ `mem[0..3]` 存放机器指令字\ `mem[8..11]` 存放待处理数据\ 指令本身也可被当作数据生成或改写],
    new: true, w: 0.8pt)

  unit(draw, (0.30, 0.90), (4.90, 2.50),
    tiny[*处理器执行引擎*\ 程序计数器 `PC` 指向下条指令\ 控制器译码驱动算术逻辑单元运算\ 循环往复推进“取指、译码、执行”],
    bg: white, c: ink, w: 0.8pt)

  line((1.75, 3.35), (1.75, 2.53), stroke: 0.85pt + accent, mark: arrow(accent))
  content((1.62, 2.94), anchor: "east", tiny(text(fill: accent)[取指令]))
  line((3.45, 2.53), (3.45, 3.35), stroke: 0.85pt + ink, mark: (start: "stealth", end: "stealth", fill: ink, scale: 0.68))
  content((3.58, 2.94), anchor: "west", tiny[读写数据])

  // 右侧：四代工艺与架构演进时间轴
  let dx = 5.55
  rect((dx, 0.60), (W, 5.95), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content(((dx + W) / 2, 5.58), anchor: "center", [*七十余年器件缩放与体系结构演进脉络*])

  let eras = (
    (4.30, 5.20, false, false,
      [*1936 至 1950 年代（图灵机与早期电子计算机）*\ 通用图灵机奠定可计算性，存储程序将换程序从重插线变为改内存]),
    (3.12, 4.02, false, false,
      [*1960 至 2004 年（集成电路、摩尔定律与登纳德缩放）*\ 晶体管每两年翻番且单管功耗同步下降，单核主频一路攀升至数 GHz]),
    (1.94, 2.84, false, true,
      [*2005 年前后（登纳德缩放终结与芯片功耗墙）*\ 漏电使面积功耗密度难降，主频停滞，体系结构转向多核与深存储层次]),
    (0.76, 1.66, true, false,
      [*2012 年至今（深度学习浪潮与领域专用异构加速）*\ GPU 与专用 AI 加速器接棒算力增长，万卡高速互连集群成为新型计算机]),
  )

  for (y0, y1, is_new, is_warn, txt) in eras {
    if is_warn {
      unit(draw, (dx + 0.30, y0), (W - 0.30, y1), tiny(txt), bg: warn.lighten(92%), c: warn, w: 0.78pt)
    } else if is_new {
      unit(draw, (dx + 0.30, y0), (W - 0.30, y1), tiny(txt), new: true, w: 0.82pt)
    } else {
      unit(draw, (dx + 0.30, y0), (W - 0.30, y1), tiny(txt), bg: white, c: ink, w: 0.75pt)
    }
  }

  for y_mid in (4.16, 2.98, 1.80) {
    line(((dx + W) / 2, y_mid + 0.12), ((dx + W) / 2, y_mid - 0.12), stroke: 0.8pt + ink, mark: arrow(ink))
  }

  content((W / 2, 0.18), anchor: "center",
    small[存储程序基本范式延续至今，物理算力增长则从“单核提频”依次转向“同构多核”与“异构专用加速集群”])
})
