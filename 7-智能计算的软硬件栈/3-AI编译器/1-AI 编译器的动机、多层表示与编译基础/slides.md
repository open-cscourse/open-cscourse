# AI 编译器的动机、多层表示与编译基础

## 算子与硬件组合爆炸及共享编译漏斗

<!-- 大纲 编译动因与范式差异 -->

![](fig/mn_funnel.svg){width=62%}

$M$ 套前端算子集与 $N$ 款异构加速芯片两两手工直连需维护 $O(M \times N)$ 套底层核函数，且未收录的新型复合子图只能退回反复读写片外 HBM 的逐算子调用。共享多层中间表示漏斗将高层算子拆解归一为核心原语集，把适配规模收敛至 $O(M + N)$ 并复用跨算子融合遍。

## 两两手工适配与共享中间表示工程量核算

::: {.并排 left=45%}
| 核算指标 | 4 前端 $\times$ 120 算子 $\times$ 6 芯片 |
| --- | --- |
| 两两手工核函数 | $2880$ 项 |
| 前端原语拆解 | $480$ 项 |
| 后端核心映射 | $192$ 项 |
| 共享漏斗合计 | $672$ 项（约 $4.29$ 倍缩减） |

```python
def adaptation_engineering_cost(num_frontends, ops_per_frontend, num_backends, core_ir_ops=32):
    """定量对比两两手工适配算子库与共享中间表示漏斗的适配开发工作量。"""
    total_frontend_ops = num_frontends * ops_per_frontend
    pairwise_kernels = total_frontend_ops * num_backends
    shared_ir_mappings = total_frontend_ops + core_ir_ops * num_backends
    saving_ratio = pairwise_kernels / shared_ir_mappings
    return {
        "pairwise_kernels": pairwise_kernels,
        "shared_ir_mappings": shared_ir_mappings,
        "saving_ratio": round(saving_ratio, 2),
    }
```
:::

训练编译须联合优化前反向图并与多卡集合通信重叠，推理编译则面向固定权重侧重缓冲区复用、低比特量化与剥离 Python 依赖。

## 传统通用编译器与 AI 编译器的本质差异

| 对比维度 | 传统通用编译器（GCC / LLVM） | 现代 AI 编译器（TVM / XLA / Inductor） |
| --- | --- | --- |
| 程序结构与别名 | 标量控制流密集，含复杂跳转与难判定指针别名 | 高维规则张量有向无环图，形状边界已知且无副作用 |
| 存储层次重心 | 依托硬件透明多级缓存，优化标量与短向量寄存器 | 直面片外 HBM 带宽墙，显式编排片上 SRAM 与显存池 |
| 硬件指令粒度 | 一维标量算术单元与一维 SIMD 短向量流水线 | 二维或三维粗粒度专用矩阵指令（张量化）与异步 DMA |
| 寻优决策方式 | 内置确定性启发式规则，优先保障极快编译速度 | 结合确定性代数规则与面向芯片代价模型的自动搜索 |

历经内嵌图融合、多层图算自动调优与大模型动静融合即时编译三个阶段后，AI 编译器负责高层融合与张量化，底层寄存器分配仍与 LLVM 协同。

## 系统优化四频段与多层中间表示架构

<!-- 大纲 多层表示与 MLIR 方言 -->

![](fig/four_bands_layers.svg){width=60%}

过早展开为扁平标量指令会丢失张量代数结构而难以实施全局融合与张量化，全程停留于黑盒算子图又缺乏循环轴与线程坐标而无法生成新核函数。现代 AI 编译器沿图级 IR、张量程序级 IR、块与线程级 IR 直至目标硬件指令级 IR 分步渐进下降。

## MLIR 统一操作结构与模块化方言

![](fig/mlir_op_structure.svg){width=62%}

MLIR 用包含 SSA 操作数、静态属性、输出结果及可递归嵌套 `Region` 的统一 `Operation` 承载从子图、结构化 `scf.for` 循环到底层指令的全部概念。各层原语封装在模块化 `Dialect` 命名空间内，并在结构化代数层完成从不可变 `tensor` 值到 `memref` 内存引用的缓冲化。

## 同模块多方言并存与渐进式部分下降

![](fig/mlir_progressive_lowering.svg){width=58%}

区别于两套独立中间表示之间一次性全图硬编码翻译，MLIR 允许外部库调用方言与结构化循环方言在同一内存模块内合法并存并按需分流。配合声明式算子规范与重写规则生成工具，每个小步转换遍仅就地替换匹配的高层操作，大幅减轻自研芯片编译栈开发负担。

## 多方言渐进分流流水线代码模拟

::: {.并排 left=43%}
| 下降阶段 | 模块内方言序列快照 |
| --- | --- |
| 初始图方言 | `tosa.matmul`、`tosa.add`、`tosa.relu` |
| 代数层融合 | `linalg.matmul`、`linalg.generic_bias_relu` |
| 同模块分流 | `func.call_extern_gemm`、`scf.for_bias_relu` |
| 底层指令集 | `func.call_extern_gemm`、`llvm.loop_bias_relu` |

```python
def progressive_dialect_lower(high_level_ops):
    """模拟多方言中间表示从高层张量图逐步部分下降为混合外部调用与底层指令的过程。"""
    stages = [list(high_level_ops)]
    # 第一步将高层图方言下降为结构化线性代数方言，并把相邻逐元素算子合并进同一结构化区域
    s1 = []
    i = 0
    while i < len(high_level_ops):
        if i + 1 < len(high_level_ops) and high_level_ops[i : i + 2] == ["tosa.add", "tosa.relu"]:
            s1.append("linalg.generic_bias_relu")
            i += 2
        elif high_level_ops[i] == "tosa.matmul":
            s1.append("linalg.matmul")
            i += 1
        else:
            s1.append(high_level_ops[i])
            i += 1
    stages.append(s1)

    # 第二步在同一模块内执行按需分流，矩阵乘绑定外部库方言，融合算子下降为结构化循环方言
    s2 = []
    for op in s1:
        if op == "linalg.matmul":
            s2.append("func.call_extern_gemm")
        elif op == "linalg.generic_bias_relu":
            s2.append("scf.for_bias_relu")
        else:
            s2.append(op)
    stages.append(s2)

    # 第三步仅把剩余循环方言继续下降至底层指令集方言，外部调用接口保持原样并存
    s3 = ["llvm.loop_bias_relu" if op == "scf.for_bias_relu" else op for op in s2]
    stages.append(s3)
    return stages
```
:::

第二步使 `func` 方言与 `scf` 方言并存于同一模块，第三步仅将循环方言下降为 `llvm` 方言并保留外部库调用接口至链接期。

## 跨层编译容器 IRModule 与目标传递风格

<!-- 大纲 跨层模块与双横轴框架 -->

![](fig/cross_layer_irmodule.svg){width=62%}

机器学习编译追求最小化运行依赖、释放异构原生算力与自动化通用优化，依托张量函数抽象解耦计算语义与具体实现。跨层容器 `IRModule` 同模块混编计算图入口 `@main`、张量循环函数与外部算子库，并按目标传递风格显式传入预分配输出缓冲区以统筹显存复用。

## 跨层模块外部库分派与尾随融合演化

::: {.并排 left=43%}
| 执行形态 | 片外全局写回次数 |
| --- | --- |
| 演化前纯图逐算子 | 3 次矩阵缓冲区写出 |
| 外部库分派矩阵乘 | 1 次写出矩阵乘结果 |
| 双重循环融合尾随 | 1 次写出偏置加激活 |
| 跨层混合演化合计 | 2 次写出（零数值误差） |

```python
def fused_bias_relu_tir(mm_buf, bias_vec, out_buf, m_dim, n_dim):
    """张量程序显式双重循环，单次遍历完成偏置相加与激活写出。"""
    for i in range(m_dim):
        for j in range(n_dim):
            val = mm_buf[i * n_dim + j] + bias_vec[j]
            out_buf[i * n_dim + j] = val if val > 0.0 else 0.0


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

矩阵乘路由至外部高性能库 `vendor_gemm`，尾随偏置与激活合并为同模块循环函数 `fused_bias_relu_tir`，省去偏置中间矩阵落回片外 HBM。

## 统领全节的双横轴优化分析坐标系

![](fig/optimization_axes.svg){width=62%}

纵轴区分严格逐位数学等价变换，以及利用浮点数结合律重排、FP16 或 INT8 混合量化与自动合成校正算子的近似松弛等价变换。横轴区分毫秒级完成的确定性手工规则，以及结合形式化验证或硬件实测代价模型在百万级候选空间离线寻优的自动搜索。

## 平坦偏移目录表与虚拟内存零拷贝映射

<!-- 大纲 交换格式与动态演进 -->

::: {.并排 left=42%}
| 对比项 | 树式 TLV 流 | 平坦偏移表 |
| --- | --- | --- |
| 定位复杂度 | $O(N)$ 顺序扫描 | $O(1)$ 目录寻址 |
| 堆内存分配 | 逐对象解包拷贝 | 零拷贝免解包 |
| 内存峰值 | 约 2 倍模型体积 | 按需页映射直读 |
| 典型代表 | Protobuf `.onnx` | `safetensors` |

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

定长偏移目录衔接对齐的原始张量字节块，配合操作系统 `mmap` 按字节偏移直接返回 `memoryview` 切片，消除冷启动内存拷贝开销。

## 从离线静态整图交换到大模型动静融合编译

![](fig/flat_mmap_vs_jit.svg){width=60%}

离线静态整图交换适用于拓扑固定的视觉模型与无 Python 端侧部署，但在大模型场景受限于高频定制融合核函数、分页键值缓存动态块表调度及跨卡集合通信。现代大模型编译栈改用 `safetensors` 零拷贝映射纯权重，并在 Python 宿主框架内通过 `torch.compile` 原位捕获热点子图即时编译。
