// 智能计算软件栈的分层，以及本节的模拟器做到哪一层。右边两列是两家真实平台上同一层的组件，
// 名字取自各自的公开文档；同一层的东西换一家芯片就要重做一遍。
#import "common.typ": *
#show: base
#let rows = (
  ([框架与模型库], [没有], [Cambricon PyTorch、TensorFlow], [PyTorch、TensorFlow]),
  ([图编译与推理引擎], [没有], [MagicMind、CNServing], [TensorRT、Triton]),
  ([集合通信库], [没有], [CNCL], [NCCL]),
  ([高性能算子库], [`tune.py` 搜出来的映射], [CNNL、CNNL-Extra、MLU-OPS], [cuDNN、cuBLAS、CUTLASS]),
  ([设备侧语言与编译器], [`kernel.h` 与 `cc` 的容量断言], [BANG C、CNCC、CNAS、CNGDB], [CUDA C、nvcc、cuda-gdb]),
  ([运行时], [`runtime.h` 的队列与启动], [CNRT], [CUDA Runtime]),
  ([驱动与监控], [没有], [CNDrv、CNDev、CNMon], [NVIDIA Driver、`nvidia-smi`]),
)
#canvas(length: 1cm, {
  import draw: *
  let w = (3.0, 3.4, 3.4, 3.1)
  let xs = (0.1, 3.2, 6.7, 10.2)
  for (i, h) in ([软件栈的一层], [本节的模拟器], [寒武纪 Neuware], [英伟达 CUDA 生态]).enumerate() {
    content((xs.at(i) + w.at(i) / 2, 5.35), text(size: 6.5pt, weight: "bold", h))
  }
  for (j, r) in rows.enumerate() {
    let y = 4.6 - j * 0.66
    for i in range(4) {
      let new = i == 1 and r.at(1) != [没有]
      rect((xs.at(i), y), (xs.at(i) + w.at(i), y + 0.56), radius: 0.08,
        stroke: 0.5pt + if new { accent } else { ink },
        fill: if i == 0 { luma(238) } else if new { accent.lighten(88%) } else { white })
      content((xs.at(i) + w.at(i) / 2, y + 0.28), text(size: 6pt, r.at(i)))
    }
  }
  content((0.1, -0.25), anchor: "west", text(size: 6.5pt)[
    换一家芯片，蓝色那一层要重写，右边两列的每一样东西都要重做一遍，这就是生态的差距所在])
})
