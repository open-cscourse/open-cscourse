// 第 3 步：终端与别的字符设备的差别在于中间多了一层行规程。蓝色是这一层，
// 它在规范模式下替程序做好行编辑与换行翻译，在原始模式下让字节原样穿过。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  let gr = arrow(ink)
  unit(draw, (0, 2.6), (2.4, 3.8), [键盘或对端\ 送来的字节])
  unit(draw, (3.4, 2.4), (7.2, 4.0), [行规程\ \ 读队列、写队列、辅助队列\ 擦除 0x7f、中断 0x03、结尾 0x04], new: true)
  unit(draw, (8.2, 2.6), (10.6, 3.8), [用户程序\ 一次 `read` 取一行])
  line((2.4, 3.2), (3.4, 3.2), stroke: 1pt + ink, mark: gr)
  content((2.9, 3.3), anchor: "south", small[`a b` 退格 `c` 换行])
  line((7.2, 3.2), (8.2, 3.2), stroke: 1pt + accent, mark: ar)
  content((7.7, 3.3), anchor: "south", small(text(fill: accent)[`a c` 换行]))
  line((8.2, 1.9), (7.2, 1.9), stroke: 1pt + ink, mark: gr)
  content((7.7, 1.75), anchor: "north", small[`h i` 换行])
  line((3.4, 1.9), (2.4, 1.9), stroke: 1pt + accent, mark: ar)
  content((2.9, 1.75), anchor: "north", small(text(fill: accent)[`h i` 回车 换行]))
  content((0, 1.2), anchor: "north-west", small[
    实测规范模式下送进去五个字节读出三个，擦除字符在行规程里就被用掉了；
    写出去的一个换行按 ONLCR 变成回车加换行。\
    把 ICANON、ECHO、OPOST 一并关掉改成原始模式，同一串字节原样进出，编辑交给程序自己做。])
})
