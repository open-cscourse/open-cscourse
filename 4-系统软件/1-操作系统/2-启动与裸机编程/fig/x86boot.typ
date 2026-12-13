// x86 一侧的启动链。复位地址与实模式取自英特尔的 Minimal Intel Architecture Boot Loader 白皮书，
// 引导扇区的签名与 EFI 系统分区取自 UEFI 规范第 5 章。蓝色是两条路线分开的地方。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  unit(draw, (0, 2.6), (3.0, 3.8), small[加电复位\ 第一条指令在 0xFFFFFFF0\ 也就是只读存储器顶端减 16])
  unit(draw, (3.5, 2.6), (6.3, 3.8), small[固件初始化\ 内存控制器、总线、\ 设备与控制台])
  line((3.0, 3.2), (3.5, 3.2), stroke: 1pt + ink, mark: arrow(ink))

  unit(draw, (7.0, 3.5), (10.6, 4.5), small[传统 BIOS：把启动盘第一个\ 512 字节扇区读到 0x7C00，\ 末两字节必须是 0x55 0xAA], new: true)
  unit(draw, (7.0, 1.9), (10.6, 2.9), small[UEFI：按 GPT 找到 FAT 格式的\ EFI 系统分区，直接按文件名\ 装入一个 PE 格式的引导程序], new: true)
  line((6.3, 3.2), (6.65, 3.2), (6.65, 4.0), (7.0, 4.0), stroke: 1pt + accent, mark: arrow(accent))
  line((6.3, 3.2), (6.65, 3.2), (6.65, 2.4), (7.0, 2.4), stroke: 1pt + accent, mark: arrow(accent))

  unit(draw, (11.1, 2.6), (13.6, 3.8), small[引导程序\ 读文件系统、显示菜单、\ 把内核装进内存])
  line((10.6, 4.0), (10.85, 4.0), (10.85, 3.2), (11.1, 3.2), stroke: 1pt + ink, mark: arrow(ink))
  line((10.6, 2.4), (10.85, 2.4), (10.85, 3.2), (11.1, 3.2), stroke: 1pt + ink, mark: arrow(ink))
})
