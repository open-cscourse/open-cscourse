#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (3.2, 6.0), (14.4, 7.6), [
    主控父智能体洁净统筹窗口（约 4K 词元） \
    #small[维护全局任务分解与写审批，隔离底层搜索与编译噪声]
  ], stroke_c: c_blue, fill_c: bg_blue)

  card(draw, (0.2, 2.6), (8.2, 4.6), [
    子智能体甲（独立临时窗口与分支） \
    #small[10 轮搜索调试消耗 20K 词元后立即销毁]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (9.4, 2.6), (17.4, 4.6), [
    子智能体乙（独立临时窗口与分支） \
    #small[10 轮日志排查完毕后彻底释放上下文]
  ], stroke_c: c_org, fill_c: bg_org)

  card(draw, (1.4, 0.3), (16.2, 1.7), [
    4 子任务累计输入词元由 784K 降至 215K（上下文垃圾回收省去 72.6%）
  ], stroke_c: c_grn, fill_c: bg_grn)

  line((5.6, 6.0), (3.4, 4.6), stroke: 1.0pt + c_org, mark: arrow(c_org))
  line((5.2, 4.6), (7.2, 6.0), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  content((2.6, 5.4), small(text(fill: c_org)[派生子任务]))
  content((7.3, 5.15), small(text(fill: c_grn)[回传 300 词元摘要]))

  line((12.0, 6.0), (14.2, 4.6), stroke: 1.0pt + c_org, mark: arrow(c_org))
  line((12.4, 4.6), (10.4, 6.0), stroke: 1.0pt + c_grn, mark: arrow(c_grn))
  content((14.9, 5.4), small(text(fill: c_org)[派生子任务]))
  content((10.3, 5.15), small(text(fill: c_grn)[回传 300 词元摘要]))

  line((4.2, 2.6), (4.2, 1.7), stroke: 0.9pt + c_grn, mark: arrow(c_grn))
  line((13.4, 2.6), (13.4, 1.7), stroke: 0.9pt + c_grn, mark: arrow(c_grn))
})
