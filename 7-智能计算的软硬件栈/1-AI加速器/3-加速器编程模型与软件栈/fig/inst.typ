// 核函数里的一条语句与硬件的一个动作一一对应，各占多少拍由小节 2 的代价模型给出。
// 下面的条形把整个核函数的 62184 拍按部件分开，数据由 ../code/p0.c 测得。
#import "common.typ": *
#show: base
#let rows = (
  (`__memcpy(nwt, …, GDRAM2WRAM)`, [片外端口搬一块权重 18432 字节], [1152 + 100]),
  (`__memcpy_2d(nin, …, GDRAM2NRAM)`, [片外端口搬一块输入，16 段共 32768 字节], [2048 + 100]),
  (`__wload(…)`, [一块 16×16 的权重从便笺移入阵列], [16]),
  (`__mma(nout, nin, …)`, [196 个输入向量逐拍推进阵列], [196 + 30 + 4]),
  (`__memcpy_2d_async(ofm, …)`, [一行输出写回片外，14 段共 896 字节], [56]),
)
#canvas(length: 1cm, {
  import draw: *
  content((0.1, 5.05), anchor: "west", small[核函数里的一条语句])
  content((5.3, 5.05), anchor: "west", small[硬件的一个动作])
  content((11.4, 5.05), anchor: "west", small[周期])
  for (i, (code, act, cyc)) in rows.enumerate() {
    let y = 4.5 - i * 0.62
    unit(draw, (0.1, y - 0.24), (4.9, y + 0.24), text(size: 6pt, code), new: true)
    line((4.95, y), (5.25, y), stroke: 0.6pt + ink, mark: arrow(ink))
    content((5.3, y), anchor: "west", text(size: 6.5pt, act))
    content((11.45, y), anchor: "west", text(size: 6.5pt, cyc))
  }
  // 整个核函数的周期分解
  let u = 0.000185
  let x0 = 0.1
  let seg = ((26760, accent.lighten(55%), [搬运 26760]), (2304, accent.lighten(20%), none),
    (33120, accent.lighten(80%), [阵列计算 33120]))
  let a = 0
  for (w, col, label) in seg {
    rect((x0 + a * u, 0.5), (x0 + (a + w) * u, 1.05), fill: col, stroke: 0.4pt + ink)
    if label != none { content((x0 + (a + w / 2) * u, 0.775), text(size: 6pt, label)) }
    a += w
  }
  line((x0 + 27912 * u, 1.05), (x0 + 27912 * u, 1.3), stroke: 0.5pt + ink)
  content((x0 + 27912 * u, 1.32), anchor: "south", text(size: 6pt)[权重移入 2304])
  line((x0, 0.35), (x0 + 62184 * u, 0.35), stroke: 0.7pt + ink,
    mark: (start: ">", end: ">", fill: ink, scale: 0.45))
  content((x0 + 62184 * u + 0.12, 0.35), anchor: "west", text(size: 6pt)[整个核函数 62184 拍])
})
