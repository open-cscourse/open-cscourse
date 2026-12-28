// 3.6.5 流片前物理/形式/电学签核关卡与 DFT（扫描链 ATPG + MBIST）架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏 [0, 6.85] GDSII/OASIS 零违例终审关卡
  rect((0, 0), (6.85, 6.80), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.42, 6.48), anchor: "center", [*GDSII 交付前零违例签核关卡*])

  unit(draw, (0.28, 4.54), (6.57, 6.12),
    align(center)[*物理可制造性（DRC / 天线 / CMP）*\
      #tiny[核验最小线宽线距与通孔包边规则\
      跨高层跳线或插二极管防天线电荷击穿栅氧\
      填冗余金属块满足 `CMP` 抛光密度窗口]],
    bg: white, c: accent)

  line((3.42, 4.54), (3.42, 4.20), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.28, 2.54), (6.57, 4.18),
    align(center)[*版图一致性与形式等价（LVS / LEC）*\
      #tiny[`LVS` 提取版图器件拓扑核验网表同构\
      `LEC` 用形式化算法严格证明 `ECO` 修补后\
      最终门级网表与黄金 `RTL` 布尔等价]],
    bg: accent.lighten(92%), c: accent)

  line((3.42, 2.54), (3.42, 2.20), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (0.28, 0.24), (6.57, 2.18),
    align(center)[*电学规则、压降与电迁移（ERC / IR / EM）*\
      #tiny[`ERC` 排查悬空栅与防闩锁衬底接触间距\
      核验功能与扫描移位瞬态动态 `IR Drop`\
      通过交直流电迁移寿命签核后交付制版]],
    bg: okcol.lighten(91%), c: okcol)

  // 右栏 [7.22, 14.15] 可测试性设计（DFT 扫描链与 MBIST）
  rect((7.22, 0), (14.15, 6.80), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.68, 6.48), anchor: "center", [*可测试性设计（扫描链与 MBIST）*])

  // 扫描链拓扑框
  rect((7.48, 3.22), (13.88, 6.12), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((10.68, 5.84), anchor: "center", tiny[*触发器替换为 `SDFF` 串成移位寄存器链*])

  unit(draw, (8.05, 4.64), (9.35, 5.44), tiny[*`SDFF 0`*\ `MUX+DFF`], bg: accent.lighten(90%), c: accent)
  unit(draw, (10.03, 4.64), (11.33, 5.44), tiny[*`SDFF 1`*\ `MUX+DFF`], bg: accent.lighten(90%), c: accent)
  unit(draw, (12.01, 4.64), (13.31, 5.44), tiny[*`SDFF 2`*\ `MUX+DFF`], bg: accent.lighten(90%), c: accent)

  line((7.56, 5.04), (8.03, 5.04), stroke: 0.9pt + warm, mark: arrow(warm))
  content((7.76, 5.30), anchor: "center", tiny(text(fill: warm)[`SI`]))
  line((9.37, 5.04), (10.01, 5.04), stroke: 0.9pt + warm, mark: arrow(warm))
  line((11.35, 5.04), (11.99, 5.04), stroke: 0.9pt + warm, mark: arrow(warm))
  line((13.33, 5.04), (13.80, 5.04), stroke: 0.9pt + warm, mark: arrow(warm))
  content((13.62, 5.30), anchor: "center", tiny(text(fill: warm)[`SO`]))

  unit(draw, (7.86, 3.40), (13.50, 4.24),
    tiny[*待测组合逻辑*（`SE=0` 捕获检出 `SA0/SA1`）],
    bg: warn.lighten(92%), c: warn)
  for cx in (8.70, 10.68, 12.66) {
    line((cx, 4.62), (cx, 4.26), stroke: 0.75pt + ink, mark: arrow(ink))
    line((cx + 0.25, 4.26), (cx + 0.25, 4.62), stroke: 0.75pt + warn, mark: arrow(warn))
  }

  unit(draw, (7.48, 1.74), (13.88, 3.04),
    align(center)[*存储器内建自测试（MBIST）与修复*\
      #tiny[片上状态机按 `March C-` 全速遍历 `SRAM`\
      探针台筛出缺陷后烧电熔丝启用冗余替换]],
    bg: white, c: okcol)

  unit(draw, (7.48, 0.24), (13.88, 1.56),
    align(center)[*三步扫描测试（移入、捕获、移出）*\
      #tiny[把深层时序状态测试降维为组合 `ATPG`\
      实测 `4` 组向量 `19` 拍 `100%` 检出 `14` 故障]],
    bg: warm.lighten(92%), c: warm)
})
