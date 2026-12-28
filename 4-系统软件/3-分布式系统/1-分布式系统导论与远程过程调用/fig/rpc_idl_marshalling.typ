// 4.3.1 Birrell & Nelson RPC 存根架构与 TLV + Varint 二进制演进编码图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 RPC 架构与 IDL 编译流 (0 .. 6.95)
  rect((0, 0.10), (6.95, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.48, 5.88), anchor: "center", [*IDL 编译生成与 RPC 跨机调用栈*])

  // 顶部 IDL 契约与编译分发
  unit(draw, (1.35, 4.78), (5.60, 5.58),
    tiny[*IDL 接口定义契约（`.proto`）*\ `service Account { Deduct }`],
    bg: purple.lighten(91%), c: purple)
  line((2.35, 4.78), (1.35, 4.26), stroke: (paint: purple, thickness: 0.8pt, dash: "dashed"), mark: arrow(purple))
  line((4.60, 4.78), (5.60, 4.26), stroke: (paint: purple, thickness: 0.8pt, dash: "dashed"), mark: arrow(purple))
  content((3.48, 4.48), anchor: "center", tiny(text(fill: purple)[编译器自动生成]))

  // 客户端三层
  unit(draw, (0.22, 3.36), (2.58, 4.22), tiny[*客户端业务层*\ `stub.deduct(req)`], bg: white, c: ink)
  line((1.40, 3.36), (1.40, 2.98), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (0.22, 1.98), (2.58, 2.96), tiny[*客户端存根 Stub*\ 参数扁平化编码\ 注入序号与时限], new: true)
  line((1.40, 1.98), (1.40, 1.60), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (0.22, 0.36), (2.58, 1.58), tiny[*RPC 传输运行时*\ 长度前缀分帧\ 内核套接字收发], bg: okcol.lighten(90%), c: okcol)

  // 服务端三层
  unit(draw, (4.37, 3.36), (6.73, 4.22), tiny[*服务端业务层*\ `Account.deduct`], bg: white, c: ink)
  line((5.55, 2.98), (5.55, 3.36), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (4.37, 1.98), (6.73, 2.96), tiny[*服务端骨架层*\ 方法路由解码\ 结果回填序列化], new: true)
  line((5.55, 1.60), (5.55, 1.98), stroke: 0.8pt + accent, mark: arrow(accent))
  unit(draw, (4.37, 0.36), (6.73, 1.58), tiny[*RPC 传输运行时*\ 事件循环拆帧\ 乱序响应写回], bg: okcol.lighten(90%), c: okcol)

  // 跨网络双向线
  line((2.58, 1.15), (4.37, 1.15), stroke: 0.9pt + accent, mark: arrow(accent))
  content((3.48, 1.38), anchor: "center", tiny(text(fill: accent)[请求帧]))
  line((4.37, 0.72), (2.58, 0.72), stroke: (paint: okcol, thickness: 0.9pt, dash: "dashed"), mark: arrow(okcol))
  content((3.48, 0.48), anchor: "center", tiny(text(fill: okcol)[响应帧]))

  // 右栏 TLV + Varint 与演进铁律 (7.22 .. 14.18, 内部框宽 6.50cm -> 每行 <= 23 字)
  rect((7.22, 0.10), (W, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.70, 5.88), anchor: "center", [*紧凑 TLV 变长编码与模式演进规则*])

  unit(draw, (7.45, 4.62), (13.95, 5.56),
    tiny[*禁直接发送原生内存块的三重障碍*\
      虚拟指针跨进程失效、大小端异构、结构体对齐填充不同],
    bg: warn.lighten(92%), c: warn)

  content((10.70, 4.38), anchor: "center", tiny[*二进制 TLV 帧布局*（仅传字段号与线型，免传字段名串）])
  unit(draw, (7.45, 3.16), (9.25, 4.16), tiny[*Tag 1B*\ `(1<<3)|0`\ 字段 `1` 整数], new: true)
  unit(draw, (9.25, 3.16), (10.80, 4.16), tiny[*Varint 2B*\ `0x96 0x01`\ 数值 `150`], bg: okcol.lighten(89%), c: okcol)
  unit(draw, (10.80, 3.16), (12.50, 4.16), tiny[*Tag+Len*\ `0x12 0x03`\ 字段 `2` 串], new: true)
  unit(draw, (12.50, 3.16), (13.95, 4.16), tiny[*UTF-8 3B*\ `63 6E 79`\ `"cny"`], bg: okcol.lighten(89%), c: okcol)

  unit(draw, (7.45, 1.88), (13.95, 2.98),
    tiny[*Varint 与 ZigZag 压缩* 最高位 `MSB=1` 指示后续字节\
      低 `7` 位拼载荷，小正数占 `1B`；负数经 ZigZag 折为正数],
    bg: white, c: accent)

  unit(draw, (7.45, 0.28), (13.95, 1.68),
    tiny[*基于唯一字段编号的前后向兼容演进铁律*\
      旧节点遇新增未知字段号按 `wire_type` 跳过或原样透传\
      废弃字段须标 `reserved` 永禁复用编号，防滚动升级串位],
    bg: purple.lighten(92%), c: purple)
})
