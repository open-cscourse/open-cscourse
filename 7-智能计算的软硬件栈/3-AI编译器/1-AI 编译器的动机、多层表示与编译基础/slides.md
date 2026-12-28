# AI 编译器的动机、多层表示与编译基础

## 本节逻辑脉络与核心问题

<!-- 大纲 编译动因与范式差异 -->

![](fig/roadmap.svg){width=74%}

承接 7.2.3 捕获的计算图，本节依次剖析算子与异构硬件组合爆炸动因、多层中间表示与 MLIR 方言机制、跨层模块与双横轴分析框架以及交换格式向动态编译的演进。

## 算子与硬件组合爆炸及共享编译漏斗

![](fig/mn_funnel.svg){width=73%}

$M$ 套前端算子与 $N$ 款加速硬件两两手工适配需维护 $O(M \times N)$ 路径且新复合算子受困于片外显存往返；共享多层中间表示漏斗将前后端解耦为 $O(M + N)$ 并复用中间优化遍。

## 传统通用编译器与 AI 编译器的本质差异

| 对比维度 | 传统通用编译器（GCC / LLVM） | 现代 AI 编译器（TVM / XLA / Inductor） |
| --- | --- | --- |
| 程序结构与别名 | 标量控制流密集，复杂分支与难判定指针别名 | 高维规则张量数据流，形状边界清晰且无副作用 |
| 存储层次重心 | 依托硬件透明缓存，优化标量与短向量寄存器 | 直面片外显存带宽墙，显式编排片上暂存与池复用 |
| 硬件指令粒度 | 一维标量算术单元与一维 SIMD 向量指令 | 二维或三维粗粒度专用矩阵指令（张量化）与异步搬运 |
| 优化决策方式 | 内置确定性启发式规则，强调极快离线编译 | 结合确定性规则与面向芯片代价模型的自动搜索调优 |

训练编译须联合维护前反向图、激活重计算与通信重叠，推理编译则面向固定权重侧重低比特量化、极致尾延迟与最小化部署依赖。

## 三层中间表示职责与 MLIR 方言基础设施

<!-- 大纲 多层表示与 MLIR 方言 -->

![](fig/mlir_dialects.svg){width=71%}

单一低层表示丢失张量代数结构，单一高层黑盒图无法表达分块与线程；MLIR 以统一递归 `Operation`（含 `Region`）和模块化方言支撑图级、循环级与硬件级表示渐进下降。

## 同模块多方言并存与渐进式部分下降

| 渐进下降阶段 | 模块内算子序列快照 | 当前阶段核心职责 |
| --- | --- | --- |
| 初始高层图方言 | `tosa.matmul` $\rightarrow$ `tosa.add` $\rightarrow$ `tosa.relu` | 承载前端捕获张量图，完成代数化简与形状推导 |
| 结构化代数融合 | `linalg.matmul` $\rightarrow$ `linalg.generic_bias_relu` | 暴露迭代轴语义，将偏置与激活合并进同一结构化区域 |
| 同模块按需分流 | `func.call_extern_gemm` $\rightarrow$ `scf.for_bias_relu` | 外部库调用方言与结构化循环方言在同一模块合法并存 |
| 底层指令集生成 | `func.call_extern_gemm` $\rightarrow$ `llvm.loop_bias_relu` | 仅把循环方言下降至指令集方言，外部调用原样保留至链接 |

结合声明式算子定义与模式改写规则，芯片与编译团队无需重复开发静态单赋值基础设施即可按小步增量方式定制多层编译流水线。

## 机器学习编译目标、跨层模块与双横轴坐标

<!-- 大纲 跨层模块与双横轴框架 -->

![](fig/irmodule_axes.svg){width=73%}

机器学习编译追求减运行依赖、释异构算力与通用自动优化；跨层 `IRModule` 同模块协同计算图、循环与外库，并沿“等价性强度”与“手工规则对比自动搜索”双横轴组织全节技术。

## 跨层 IRModule 混合分派与循环融合代码示意

::: {.并排 left=48%}
```python
def fused_bias_relu_tir(mm_buf, bias_vec, out_buf, m_dim, n_dim):
    """张量程序显式双重循环，单次遍历完成偏置相加与激活写出。"""
    for i in range(m_dim):
        for j in range(n_dim):
            val = mm_buf[i * n_dim + j] + bias_vec[j]
            out_buf[i * n_dim + j] = val if val > 0.0 else 0.0
```

```python
class CrossLayerIRModule:
    """同模块容纳计算图节点、张量循环函数与外部库符号的跨层容器。"""

    def __init__(self, graph_steps):
        self.graph_steps = list(graph_steps)
        self.tir_functions = {}
        self.extern_libs = {}

    def lower_matmul_and_fuse_epilogue(self):
        """矩阵乘改写为外部库分派，偏置与激活合并为张量循环函数。"""
        self.extern_libs["vendor_gemm"] = vendor_matmul_lib
        self.tir_functions["fused_bias_relu"] = fused_bias_relu_tir
        self.graph_steps = [
            ("call_extern", "vendor_gemm"),
            ("call_tir", "fused_bias_relu"),
        ]
```
:::

同一模块将矩阵乘路由至外部高性能库并将尾随逐元素子图合并为显式双重循环函数，保持输出精确一致的同时消去中间张量片外写回。

## 开放交换格式与大模型动静融合编译演进

<!-- 大纲 交换格式与动态演进 -->

![](fig/exchange_vs_jit.svg){width=73%}

ONNX 离线静态整图导出在固定拓扑与无 Python 端侧部署中行之有效；面对大模型高频定制核函数、动态分页键值缓存与多卡并行，主流栈转向平坦权重加载配原位动静融合即时编译。

## 平坦偏移目录表与虚拟内存零拷贝权重映射

::: {.并排 left=52%}
```python
def pack_flat_tensor_archive(named_tensors):
    """构造带定长偏移目录表的平坦权重归档以支持零拷贝直读。"""
    entries = list(named_tensors.items())
    # 头部含 4 字节张量数与每项 24 字节的定长偏移目录
    header_size = 4 + 24 * len(entries)
    dir_chunks = [struct.pack("<I", len(entries))]
    payload_chunks = []
    cur_offset = header_size
    for name, values in entries:
        raw_name = name.encode("utf-8")[:16].ljust(16, b"\x00")
        raw_data = struct.pack(f"<{len(values)}f", *values)
        dir_chunks.append(struct.pack("<16sII", raw_name, cur_offset, len(values)))
        payload_chunks.append(raw_data)
        cur_offset += len(raw_data)
    return b"".join(dir_chunks) + b"".join(payload_chunks)
```

```python
def zero_copy_slice_tensor(buffer_obj, target_name):
    """扫描定长偏移目录表，以零拷贝内存视图直接切片目标张量。"""
    view = memoryview(buffer_obj)
    (num_tensors,) = struct.unpack_from("<I", view, 0)
    for idx in range(num_tensors):
        raw_name, byte_offset, count = struct.unpack_from("<16sII", view, 4 + idx * 24)
        name = raw_name.rstrip(b"\x00").decode("utf-8")
        if name == target_name:
            return view[byte_offset : byte_offset + count * 4], count
    raise KeyError(target_name)
```
:::

相比从头扫描解包并拷贝堆对象的变长字节流，平坦偏移表配合 `mmap` 按字节偏移以 `memoryview` 直接切片目标权重，实现 $O(1)$ 零拷贝加载。
