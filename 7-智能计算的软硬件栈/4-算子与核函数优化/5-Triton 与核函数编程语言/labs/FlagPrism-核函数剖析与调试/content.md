# FlagPrism 核函数剖析与调试

在深度学习系统中，当模型训练或推理的性能瓶颈下沉到加速卡算子层，或者自定义核函数（kernel）出现非数值（`NaN`）、无穷大（`Inf`）与精度漂移时，传统面向中央处理器（CPU）的剖析与调试手段便会同时失效。一方面，单次模型前向计算可能在后台异步发射数百至上千个核函数，若仅观察主机侧 Python 函数耗时，根本无法分辨哪个核函数受限于片外显存带宽、哪个核函数受限于片上归约计算。另一方面，单个核函数在加速卡上往往由成百上千条并行通道（lane）同时执行，既不能像单线程程序那样随意挂载交互式断点单步跟踪，也难以在经过多层编译器中间表示（IR）变换、循环展开与指令重排之后，直接把底层机器指令的异常还原回高层源代码行。

为解决跨芯片算子开发中的可观测性难题，开源统一编译栈 FlagTree（支持多种国产加速卡与通用图形处理器的 Triton 3.6 编译器生态）内置了跨硬件核函数观测工具集 FlagPrism。它由宏观性能剖析器（Profiler）与核内语句级调试器（Debugger）两部分组成，向上对开发者保持统一的 Python 与 Triton 语言标注接口，向下通过后端适配层对接不同加速卡的编译器中间表示与厂商硬件探针。

本章结合天数智芯（Iluvatar CoreX）BI-V150 加速卡上的完整配套实验代码（位于 FlagOS 开源课程仓库 `https://github.com/flagos-ai/OpenCourse` 的 `labs/modules/module-05/iluvatar-corex-bi-v150/FlagPrism` 目录），从跨芯片编译插桩原理、待测 Triton 核函数代码精读、性能剖析与双子树报告判读，一路讲到核内逐语句异常溯源与通道级张量转储，帮助读者建立起异构加速器核函数性能分析与正确性排错的完整方法体系。全套实操命令在单卡容器上的机器执行时间约 15 分钟，配合代码研读与结果分析建议安排 1.5 至 2 学时。

## FlagPrism 跨芯片观测架构与实验环境

### 编译期源码映射与运行期观测解耦原理

理解核函数剖析与调试工具的核心，在于看清它如何跨越“高层 Python 语法—多层编译器中间表示—底层并行硬件执行”之间的语义鸿沟。在 Triton 编译流水线中，开发者编写的一行核内语句（例如带掩码的块加载 `x = tl.load(x_ptr + offsets, mask=mask, other=0.0)`）在下降过程中会被拆解为标量广播（`tt.splat`）、向量指针偏移（`tt.addptr`）与实际访存指令（`tt.load`）等多个中间表示节点，随后还可能经历指令调度与融合。如果在设备运行期直接把源码字符串塞进显存缓冲区，庞大的文本开销会严重干扰核函数原有的访存行为；反之，如果只采集底层硬件计数而不保留编译映射，事后便无法将测量结果归属回对应的源代码语句。

FlagPrism 通过“编译期静态源码映射”与“运行期紧凑记录缓冲”相分离的双端架构解决这一矛盾，整体数据流如下图所示。

![FlagPrism 的编译期源码映射与运行期观测解耦架构。编译阶段在主机侧保存携带语句与算子编号的静态源码映射表，并向设备核函数织入紧凑的缓冲写指令；运行结束后主机解码器按编号将设备端紧凑记录与可选的厂商硬件探针数据重新关联回高层源码。](fig/architecture.svg){width=94%}

在编译阶段，FlagTree 前端抽象语法树（AST）与中间表示转换遍会扫描被观测的核函数，为每个作用域、每条源码语句和每个中间表示算子分配紧凑的整数标识符（`scope_id`、`statement_id` 与 `op_id`），并将源代码文本、行列号、已知数据类型、逻辑张量形状以及访存地址空间等静态元信息保存在主机内存中，构成一张源码映射表（source map）。与此同时，插桩遍将轻量的采集指令织入核函数设备代码；为了把设备端记录缓冲区的地址传给核函数而不改动用户编写的核函数参数签名，运行时仅在需要动态采集的核函数启动接口末尾自动追加一个隐藏控制指针（`debug_launch_hidden_arg`），其余未插桩核函数的调用约定完全不受影响。

在运行阶段，Profiler 与 Debugger 站在同一架构底座上按各自关注的问题分路采集，两者的职责分工与运行路径对比如下图所示。

![FlagPrism Profiler 与 Debugger 在天数智芯 BI-V150 平台上的运行路径与分工对照。Profiler 通过外部命令行包裹启动并驱动厂商 ixKN 硬件探针重放核函数，生成 Hatchet 层次性能树；Debugger 在编译期直接将统计与转储指令编入核函数，使用普通 Python 即可逐语句导出数值与地址报告。](fig/workflow.svg){width=94%}

阅读本实验的配套代码与终端日志时，需要了解三项与天数智芯软件栈相关的平台机制。第一，天数智芯在开源工具链中同时拥有 `iluvatar`、`CoreX` 与 `tianshu` 三个等价标识，命令行参数或底层日志中出现任一名称均指代同一平台（实验硬件型号为 `BI-V150`）。第二，CoreX 驱动层实现了与 CUDA 兼容的设备运行时语义，因此配套 PyTorch 与 Triton 脚本中统一使用 `device="cuda"` 分配显存并调用 `torch.cuda.synchronize()` 等待设备流完成。第三，在性能剖析路径上，天数智芯提供底层进程级硬件重放探针 `ixkn-cli`（简称 `ixKN`）；FlagPrism 在此与底层探针协同工作，由 `flagtree-profiler` 命令行包裹器在进程启动时驱动 `ixKN` 采集硬件数据，再将其与编译器中间表示层估算出的读写字节数及上层 Python 作用域汇总为统一的跨平台报告。

### 实验平台基线与软件安装

本实验在配备单张天数智芯 BI-V150 加速卡的 Linux 容器环境（Ubuntu 24.04，root 用户）中进行。动手安装前，可先在终端运行 `ixsmi` 与 `python3.12 --version` 核对软硬件基线。

| 环境要素 | 实验平台基线配置 |
| --- | --- |
| 加速卡与驱动（`ixsmi`） | `Iluvatar BI-V150`（32768 MiB 显存），IX-ML 4.4.0，CoreX 驱动 4.5.0 |
| 厂商底层工具 | `/usr/local/corex/bin/` 目录下包含 `ixsmi`、`ixsys` 与剖析探针 `ixkn-cli` |
| Python 与框架版本 | `/usr/local/bin/python3.12`（3.12.11），预装 `torch 2.10.0+corex.4.5.0` |
| 科学计算与绘图库 | 预装 `numpy 1.26.4`（受约束 `numpy < 2`）、`matplotlib 3.11.1`、`pandas 3.0.5` |
| 系统环境变量 | 已默认导出 `COREX_VERSION=4.5.0` 与 `/usr/local/corex/lib64` 动态库路径 |

首先将开源课程仓库中 `labs/modules/module-05/iluvatar-corex-bi-v150/FlagPrism` 目录拷贝或克隆至实验机的 `/root/flagprism-lab/` 目录。该目录下包含两个独立的实验子目录，其中 `flagtree_profiler/` 存放性能剖析脚本 `exp_profiler_tianshu.py`、`exp_basic_usage.py` 与能力对比绘图脚本 `make_gap_charts_profiler.py`；`flagtree_debugger/` 存放调试主脚本 `exp_debugger_tianshu.py`、异常捕获脚本 `exp_catch_nan.py`、报告汇总可视化工具 `flagprism_report_summary.py` 与对比绘图脚本 `make_gap_charts_debugger.py`。

FlagPrism 的剖析器与调试器在开启联合构建开关（`TRITON_BUILD_FLAGPRISM=ON`）时被统一编译进同一个 FlagTree 预编译轮子（wheel）包中。进入工作目录，先清理可能存在的社区版 `triton` 以免命名空间冲突，再指定 FlagOS 托管软件源安装天数智芯专用构建版本。

```bash
cd /root/flagprism-lab
python3 -m pip uninstall -y triton
RES="--index-url=https://resource.flagos.net/repository/flagos-pypi-hosted/simple"
python3.12 -m pip install flagtree===0.7.1a1+iluvatar3.6 $RES
```

安装完成后，依次验证 Profiler 模块、底层原生采集扩展、两个命令行可执行程序、Debugger 编译与运行时双侧绑定、核内语言扩展模块 `flagtree.language` 以及内置 Triton 版本。

```bash
python3.12 -c "import flagtree.profiler as p; print('profiler OK', p.__file__)"
python3.12 -c "import flagtree.profiler._native; print('native OK')"
which flagtree-profiler flagtree-profiler-viewer
python3.12 -c "import flagtree.debugger as d; print('debugger OK', d.__file__); print('available =', d.is_available())"
python3.12 -c "import flagtree.language as ftl; print('ftl OK')"
python3.12 -c "import triton; print(triton.__version__)"
```

当终端依次打印出 `/usr/local/bin/flagtree-profiler` 与 `/usr/local/bin/flagtree-profiler-viewer` 路径、`available = True`、`ftl OK` 以及版本号 `3.6.0` 时，说明全套编译与观测组件均已就绪。

::: 小贴士
安装环节有两处细节值得留意。第一，基础容器通常未预装社区版 `triton`，因此 `pip uninstall` 提示跳过未安装包属于正常现象；但安装 `flagtree` 时切勿遗漏 `$RES` 参数，否则 `pip` 只会检索默认阿里云公共镜像并报错找不到定制包。第二，FlagTree 区分仅含编译器的精简包（core-only）与联合构建包，只有 `d.is_available()` 返回 `True` 才代表编译器侧插桩与运行时侧传输绑定同时可用。
:::

## 待测 Triton 核函数与剖析标注代码精读

在启动剖析器之前，有必要先打开 `flagtree_profiler/exp_profiler_tianshu.py` 读懂实验所测量的两个目标核函数及其性能标注结构。只有先算清每个核函数在理论上应当读写多少字节、执行多少次浮点运算、采用何种指针寻址模式，后续面对剖析器与调试器输出的各项指标时才能一眼辨别合理与异常。

### 访存受限核函数 vector_add 与行归约核函数 rmsnorm

实验刻意挑选了计算特征截然不同的两个基础算子作为对照。第一个算子是一维逐元素向量加法 `vector_add_kernel`，其核心源码如下所示。

```python
@triton.jit(launch_metadata=add_metadata)
def vector_add_kernel(x_ptr, y_ptr, out_ptr, n_elements, BLOCK_SIZE: tl.constexpr):
    pid = tl.program_id(axis=0)
    offsets = pid * BLOCK_SIZE + tl.arange(0, BLOCK_SIZE)
    mask = offsets < n_elements
    x = tl.load(x_ptr + offsets, mask=mask)
    y = tl.load(y_ptr + offsets, mask=mask)
    tl.store(out_ptr + offsets, x + y, mask=mask)
```

这段代码体现了块级核函数编程的标准范式。主机侧按总元素数 $N = 2^{20}$（即 `1,048,576` 个单精度浮点数）和编译期常量块大小 `BLOCK_SIZE = 1024`，启动一维网格 `(triton.cdiv(n, 1024),)` 共 1024 个并行程序实例。每个实例通过 `tl.program_id(axis=0)` 取得自身块编号 `pid`，与块内连续偏移 `tl.arange(0, BLOCK_SIZE)` 相加后得到长度为 1024 的全局元素下标向量 `offsets`，再通过布尔掩码 `mask = offsets < n_elements` 保护非整除尾块不越界。从硬件负载看，每计算 1 个输出元素需要读取 `x` 与 `y` 各 4 字节、写回 `out` 4 字节，总访存量为 $12\text{ B}$ 而浮点加法仅 1 次，算术强度（每搬运 1 字节所做的浮点运算次数）低至 $1 / 12 \approx 0.083\text{ FLOP/B}$，单次全量运行总共搬运 $2^{20} \times 12 = 12{,}582{,}912\text{ B}$（恰好 $12\text{ MiB}$），属于典型的片外显存带宽受限核函数。

第二个算子是大语言模型中广泛使用的均方根归一化 `rmsnorm_kernel`。给定形状为 $(M, K) = (2048, 1024)$ 的二维输入张量 $X$ 与长度为 $K$ 的缩放权重向量 $w$，它对每一行独立计算 $\text{RMS}(x) = \sqrt{\frac{1}{K}\sum_{j=0}^{K-1} x_j^2 + \epsilon}$ 并输出归一化结果，源码如下所示。

```python
@triton.jit(launch_metadata=rmsnorm_metadata)
def rmsnorm_kernel(x_ptr, w_ptr, out_ptr, n_rows, n_cols, eps,
                   BLOCK_SIZE: tl.constexpr):
    row = tl.program_id(axis=0)
    cols = tl.arange(0, BLOCK_SIZE)
    mask = cols < n_cols

    x = tl.load(x_ptr + row * n_cols + cols, mask=mask, other=0.0)
    xf = x.to(tl.float32)
    mean_sq = tl.sum(xf * xf, axis=0) / n_cols
    rstd = 1.0 / tl.sqrt(mean_sq + eps)

    w = tl.load(w_ptr + cols, mask=mask, other=0.0)
    out = (xf * rstd).to(x.dtype) * w
    tl.store(out_ptr + row * n_cols + cols, out, mask=mask)
```

与向量加法相比，`rmsnorm_kernel` 在任务划分、计算密度和指针构造三方面都有显著变化。第一，主机侧按行数启动 `grid = (n_rows,)` 共 2048 个实例，并将 `BLOCK_SIZE` 取为不小于列宽 `n_cols` 的最小二的幂（此处恰好为 1024），使单个程序实例能够把整行数据一次性读入片上寄存器与高速缓冲完成块内归约 `tl.sum`，省去了多次往返片外显存的中间结果落地；注意掩码越界填充值必须显式设为 `other=0.0`，否则未初始化通道的垃圾值会污染平方和归约结果。第二，每个元素依次经历平方、归约累加、乘倒数标准差与乘缩放权重约 4 次浮点运算，算术强度提升至约 $0.33\text{ FLOP/B}$，同时多出了块内跨通道树形归约与超越函数开方开销。第三，它的行元素地址表达式为 `x_ptr + row * n_cols + cols`，基地址偏移包含运行期标量乘法 `row * n_cols`，这与 `vector_add` 的纯一维仿射连续偏移在编译器静态分析难度上存在本质区别，直接关联后文第四节调试器的地址可证性表现。两个核函数的结构与访存特征对比如下图所示。

![实验两个核心 Triton 核函数的任务划分、算术强度与指针链形态对比。左侧 vector_add 采用编译期可证的一维仿射连续指针且完全受限于访存带宽，右侧 rmsnorm 按行驻留片上执行平方和归约并采用二维运行期跨步指针。](fig/kernels_mem.svg){width=94%}

### 理论指标注入钩子与层次化语义作用域

仅仅采集底层核函数的名字和耗时并不足以回答“算子究竟跑得快不快，以及它是被模型的哪一个高层阶段调用的”。为此，`exp_profiler_tianshu.py` 结合了 FlagPrism Profiler 的两项核心编程接口。

第一项是通过 `@triton.jit(launch_metadata=...)` 挂载发射元数据回调函数（须在开启剖析器时配合 `hook="triton"` 生效）。硬件探针并不知道某个核函数在算法意义上应当做多少次有效运算，而回调函数可以在每次发射前根据输入张量维度精确计算出理论浮点运算量 `flops32` 与理论访存字节数 `bytes` 并注入报告树。

```python
def add_metadata(grid, metadata, args):
    n = args["n_elements"]
    return {
        "name": "vector_add",
        "flops32": float(n),
        "bytes": int(n * 4 * 3),
    }

def rmsnorm_metadata(grid, metadata, args):
    rows, cols = args["n_rows"], args["n_cols"]
    return {
        "name": "rmsnorm",
        "flops32": float(rows * cols * 4),
        "bytes": int(rows * cols * 4 * 3),
    }
```

第二项是代码区段语义打标。FlagPrism 支持两种上下文组织模式，一种是 `context="python"` 模式，自动按核函数被调用时的 Python 文件名、函数名与行号生成调用栈标签；另一种是脚本所采用的 `context="shadow"` 模式，由开发者通过 `profiler.scope`、`profiler.cpu_timed_scope` 与 `profiler.state` 主动构建清晰的业务模块层次，如下所示。

```python
    # 先做一次预热并同步，避免首次即时编译耗时混入正式剖析区间
    vector_add(x, y)
    rmsnorm(m, w)
    torch.cuda.synchronize()

    # scope 第二个参数可附加该业务区段自定义的理论指标字典
    with profiler.scope("elementwise", {"bytes": n * 4 * 3}):
        for _ in range(20):
            out_add = vector_add(x, y)

    with profiler.scope("normalization"):
        with profiler.cpu_timed_scope("rmsnorm_host"):
            for _ in range(20):
                out_norm = rmsnorm(m, w)

    # state 用于在调用路径末尾追加状态后缀，方便按阶段分类聚合
    with profiler.scope("mixed"):
        with profiler.state("fused_region"):
            with profiler.scope("add_in_mixed"):
                vector_add(x, y)
            with profiler.scope("norm_in_mixed"):
                rmsnorm(m, w)
```

同目录下的辅助脚本 `exp_basic_usage.py` 还展示了另外两种纯 Python 侧会话控制接口，即包裹整函数的 `profiler.profile(my_workload, name="basic_profile_fn", context="python")(x, y)`（在当前天数后端上直接返回被测函数计算得到的输出张量，随后需调用 `profiler.finalize()` 关闭会话），以及允许中途暂停跳过无关区段的 `start`、`deactivate`、`activate` 与 `finalize` 组合。运行 `python3.12 exp_basic_usage.py` 观察终端打印即可快速熟悉这两组会话接口的调用生命周期。

::: 小贴士
在天数智芯 BI-V150 平台上，`exp_basic_usage.py` 仅适合在终端运行以了解会话生命周期，不要对其产出的 `basic_profile_fn.hatchet` 或 `basic_region.hatchet` 调用 `flagtree-profiler-viewer`。原因在于天数底层的 `ixKN` 硬件采集器属于外部进程级探针，不通过命令行包裹器启动时，纯 Python 内嵌会话写出的 `.hatchet` 文件只包含空的 `ROOT` 节点（同目录下的 `.vendor.json` 会在 `degrade_reasons` 字段说明需由外部包裹器提供厂商数据），查看器读取空树时会触发 `IndexError`；反之，由于命令行包裹器自身已经接管了全局唯一会话，也不能再用 `flagtree-profiler --ixkn` 去包裹内部自行开关多段会话的 `exp_basic_usage.py`。正式采集设备性能数据时，统一采用 `exp_profiler_tianshu.py` 的 `scope` 作用域写法配合外部命令行包裹器即可。
:::

## 核函数性能剖析实操与数据解读（Profiler）

### 步骤一 单次直跑基准与受控硬件重放采集

进入 `flagtree_profiler` 目录后，推荐分两步执行采集。第一步先不挂载 `ixKN` 硬件重放探针，直接用 Python 运行一次主脚本，既完成 Triton 核函数的首次即时编译（JIT）与功能核验，又留存一份仅反映进程内中间表示（IR）采集路径的单次发射耗时基准文件。

```bash
cd /root/flagprism-lab/flagtree_profiler
python3.12 exp_profiler_tianshu.py
cp prof_tianshu.hatchet prof_tianshu_direct.hatchet
```

此处随手把直跑生成的 `prof_tianshu.hatchet` 复制备份为 `prof_tianshu_direct.hatchet`，以免被下一步的正式重放测量覆盖。

第二步启动挂载 `ixKN` 探针的正式硬件剖析。为了采集多个性能计数器组，底层硬件探针需要对每次拦截到的核函数执行多轮重放（kernel replay）。如果使用最简命令 `flagtree-profiler --ixkn -b iluvatar -c shadow -k triton -n prof_tianshu exp_profiler_tianshu.py`，探针会对脚本内的全部核函数发射执行完整重放（实测共 48 轮，耗时约 82 秒）。在实际工程中，通常附加范围限定参数跳过最初的预热发射并限制最大采集发射次数，以大幅缩短剖析等待时间。

```bash
flagtree-profiler --ixkn -b iluvatar -c shadow -k triton -n prof_tianshu \
  --ixkn-devices 0 --ixkn-section all --ixkn-launch-skip 2 --ixkn-launch-count 20 \
  --ixkn-export-profile prof_tianshu.ixkn exp_profiler_tianshu.py
```

命令中各参数的分工十分清晰。`-b iluvatar` 指定天数后端（写 `tianshu` 或 `corex` 完全等价）；`-c shadow` 与 `-k triton` 分别激活前文代码中的 `profiler.scope` 语义树和 `launch_metadata` 理论指标钩子；`--ixkn-devices 0` 与 `--ixkn-section all` 指定采集 0 号卡上的全部可用指标集；`--ixkn-launch-skip 2` 与 `--ixkn-launch-count 20` 跳过前 2 次预热发射并精确采集后续 20 次发射；`--ixkn-export-profile` 则将底层 `ixkn-cli` 的原始重放记录一并落盘备份（机器较忙时可先将 `--ixkn-launch-count` 设为 `4` 快速验证整条链路）。

::: 小贴士
执行上述两步采集时，请留意四项实机运行特征。第一，首次运行脚本时 Triton 需要后台编译两个核函数，终端会静默等待约 70 至 80 秒才打印 `profile written out: prof_tianshu.hatchet (aggregated)`，属于正常的后台即时编译过程。第二，`flagtree-profiler --ixkn` 成功跑完并完整写出文件后，进程退出状态码仍固定为 `245`，若将其写入自动化脚本切勿开启 `set -e` 或用 `$?` 判成败，应直接检查 `.hatchet` 文件是否非空。第三，重放日志前两行出现的超长 C++ 模板核函数名来自 `torch.randn` 初始化随机输入张量的过程；若想在大型脚本中彻底滤除框架初始化核函数，可额外加上 `--ixkn-kernel-name` 正则过滤参数。第四，`--ixkn-export-profile prof_tianshu.ixkn` 实际落盘的文件名会自动附带后缀，即 `prof_tianshu.ixkn.ixkn-rep`，同时日志中打印的 `HOST MEMORY` 重放提示说明当前路径因涉及主机侧内存交互而未读取加速卡内部硬件计时器，仅保留主机侧同步发射耗时。
:::

### 步骤二 Hatchet 性能树查询与双子树结构解读

剖析生成的 `.hatchet` 文件本质上是包含层次调用树与节点指标字典的 JSON 文件，配套查看器 `flagtree-profiler-viewer` 依赖开源性能分析库 `llnl-hatchet` 对其做树状渲染、筛选与排序。首次查看前先安装该依赖库。

```bash
pip install llnl-hatchet
```

不同加速卡后端导出的性能指标集合差异很大。使用查看器的第一条铁律是**永远先用 `--list` 列出当前文件内真实存在的指标名称**，再挑选指标传入 `-m` 查询。

```bash
flagtree-profiler-viewer --list prof_tianshu.hatchet
```

在 BI-V150 上，`--list` 会列出两类指标。第一类是 19 项包含性指标（inclusive metrics，在报表中标有 `(inc)`，意味着子节点的数值会向上汇总累加到父节点上），涵盖脚本注入的 `bytes` 与 `flops32`、主机侧核函数发射耗时 `flagtree.ir.host_launch_duration_ns`、中间表示层统计的读写字节 `flagtree.ir.memory_read_bytes` / `flagtree.ir.memory_write_bytes` / `flagtree.ir.memory_access_bytes` 等；第二类是 1 项排他性指标（exclusive metric，标有 `(exc)`，仅统计当前节点自身而不向父节点累加以免重复计时），即 `cpu_time`（此外像 `device_id` 这类静态属性在报表中标为 `(pty)`，同样不参与累加）。

::: 小贴士
安装与查询时有两个常见小坑。其一，查看器依赖的 PyPI 包名是 `llnl-hatchet`（切勿误装同名无关包 `hatchet`）；安装时 `pip` 会将镜像预装的 `pandas` 从 `3.0.5` 调整至 `2.3.3` 并提示一条 `torchdebug` 版本约束警告，本实验全程不用到 `torchdebug`，可放心忽略。其二，切勿照搬英伟达文档直接运行 `-m time/ns`，当前平台没有名为 `time` 的指标，直接运行会立即抛出 `RuntimeError: Metric time is not found`。
:::

确认指标名称后，依次查询核函数耗时与脚本注入的理论业务量，并用 `-i` 参数演示按关键字过滤节点。

```bash
flagtree-profiler-viewer -m flagtree.ir.host_launch_duration_ns,cpu_time/ns prof_tianshu.hatchet --print-sorted
flagtree-profiler-viewer -m bytes,flops32 prof_tianshu.hatchet --print-sorted
flagtree-profiler-viewer -m flagtree.ir.host_launch_duration_ns prof_tianshu.hatchet -i "rmsnorm"
```

在 BI-V150 上，前两条查询会打印出如下结构清晰的层次树（节选核心节点）。

```text
Metrics: flagtree.ir.host_launch_duration_ns (inc) | cpu_time/ns (inc)
275429297.000 nan ROOT
├─ nan nan elementwise
│  └─ nan nan vector_add
├─ nan nan normalization
│  └─ nan 47054669704.000 rmsnorm_host
├─ 151923300.000 nan rmsnorm_kernel
│  ├─ nan nan 11:tt.load load
│  └─ ...
└─ 123505997.000 nan vector_add_kernel
```

```text
Metrics: bytes (inc) | flops32 (inc)
843055104.000 207618048.000 ROOT
├─ 264241152.000 20971520.000 elementwise
│  └─ 251658240.000 20971520.000 vector_add
├─ 503316480.000 167772160.000 normalization
│  └─ 503316480.000 167772160.000 rmsnorm_host
└─ nan nan vector_add_kernel
```

仔细对照这两段输出，可以发现每张表里都恰好有一半节点显示为 `nan`。这正是前文多源观测架构的自然体现，其内部树结构如下图所示。

![prof_tianshu.hatchet 中的双子树并存机制。Python 侧通过 scope 与 launch_metadata 构造的语义标签树和底层运行时按核函数名构造的采集树共同挂在 ROOT 下但互不合并，各自只填充本路径采集的指标列。](fig/profiler_trees.svg){width=94%}

在第一张耗时表中，理论字节数全部对得上代码精读时的手算结果。单次 `vector_add` 注入 $12{,}582{,}912\text{ B}$，循环 20 次得到子节点 `251,658,240 B`，再加上外层 `with profiler.scope("elementwise", {"bytes": n * 4 * 3})` 额外注入的 1 次 `12,582,912 B`，父节点精确汇总为 `264,241,152 B`；`rmsnorm` 单次 $2048 \times 1024 \times 12 = 25{,}165{,}824\text{ B}$，循环 20 次精确汇总为 `503,316,480 B`。

### 步骤三 重放耗时对比、指令级访存分解与能力图谱

为什么在 `ixKN` 报告中，仅搬运十余兆字节的 `rmsnorm_kernel` 与 `vector_add_kernel` 发射耗时分别高达 `151.92 ms` 与 `123.51 ms`，而 `rmsnorm_host` 的 `cpu_time` 甚至达到 `47.05 s`？把步骤一事先备份的单次直跑文件 `prof_tianshu_direct.hatchet` 拿出来做一次对照查询，再进一步展开核函数内部的中间表示指令访存字节，答案便水落石出。

```bash
flagtree-profiler-viewer -m flagtree.ir.host_launch_duration_ns,cpu_time/ns prof_tianshu_direct.hatchet --print-sorted
flagtree-profiler-viewer -m flagtree.ir.memory_read_bytes,flagtree.ir.memory_write_bytes prof_tianshu.hatchet
```

直跑文件输出的 `rmsnorm_kernel` 与 `vector_add_kernel` 耗时分别为 `320,656 ns`（`0.321 ms`）与 `381,527 ns`（`0.382 ms`）。这才是无重放干扰下真实的主机侧核函数发射耗时；而在挂载 `ixKN` 时，探针在测量区间内对核函数做了数十轮硬件重放，既把每次重放的发射耗时全部累加进了百毫秒级的报告数字，也把漫长的设备重放等待一并计入了外层 `cpu_timed_scope` 的挂钟时间（约 45 至 47 秒）。因此在解读任何基于核函数重放的剖析报告时，重放模式下的时间只用于观察不同核函数之间的相对轻重，绝不能直接当作线上单次执行的真实延迟。

同时，第二条读写字节查询会在 `rmsnorm_kernel` 节点下方展开 `11:tt.load`、`13:tt.reduce` 等 Triton IR 指令子节点，其中 `11:tt.load` 准确报告了读取输入矩阵 $2048 \times 1024 \times 4 = 8{,}388{,}608\text{ B}$ 的访存量，而所有子指令节点的耗时列均为 `nan`。这说明当前编译插桩路径已经能够提供精确到**核内单条访存指令的数据流量分解**。

最后运行能力对比绘图脚本，生成 `gap_1_radar.png`（多维能力雷达图）、`gap_2_injected.png`（理论注入零偏差验证）、`gap_3_duration.png`（双核重放耗时对比）与 `gap_4_availability.png`（平台指标可用性矩阵）四张总结图，直观回顾当前路径下哪些指标可直接依赖、哪些细粒度硬件计数器（如卡内真实周期、显存带宽利用率与流多处理器占用率）受限于不同芯片私有硬件监控单元而暂未开放。

```bash
python3 make_gap_charts_profiler.py
```

::: 小贴士
`make_gap_charts_profiler.py` 与下一节的 `make_gap_charts_debugger.py` 均使用内置基准实验数值绘制平台能力参考图（镜像无中文字体时会自动平滑回退为清晰的英文图例），用于辅助课堂直观讲解跨芯片剖析器的指标覆盖版图；若想替换为自己修改参数后的测量值，直接编辑脚本顶部的常量字典重新运行即可。
:::

## 核内语句插桩与多级排错实操（Debugger）

定位出慢核函数或发现模型输出异常之后，下一步就要深入核函数内部核查每一条语句的计算结果与访存地址。与必须在进程启动瞬间从外部挂载的 `ixKN` 探针不同，FlagPrism Debugger 完全通过 FlagTree 编译期中间表示插桩与进程内运行时传输工作，因此无需任何外部命令行包裹器，直接用 `python3.12` 运行目标脚本即可。

### 核内定向采集接口与配置体系

打开 `flagtree_debugger/exp_debugger_tianshu.py`，可以看到一套标准的核内调试配置与插桩代码由主机侧管线初始化和核内区间标记两部分组成。

```python
RECORD_LEVEL = int(os.environ.get("FLAGTREE_DEBUGGER_RECORD_LEVEL", "1"))
ADDR_LEVEL = int(os.environ.get("FLAGTREE_DEBUGGER_ADDR_LEVEL", "1"))
RECORD_LEVEL_CE = tl.constexpr(RECORD_LEVEL)
ADDR_LEVEL_CE = tl.constexpr(ADDR_LEVEL)

debugger.configure(
    output_dir= Path("/tmp/flagtree_debugger_tianshu"),
    record_capacity=4096,
    export_raw_records=False,
)
# 必须在待调试的 Triton 核函数首次编译之前激活调试管线
debugger.activate(level=RECORD_LEVEL, addr_level=ADDR_LEVEL)

@triton.jit
def vector_add_kernel(x_ptr, y_ptr, out_ptr, n_elements, BLOCK_SIZE: tl.constexpr):
    pid = tl.program_id(0)
    offsets = pid * BLOCK_SIZE + tl.arange(0, BLOCK_SIZE)
    mask = offsets < n_elements

    ftl.debug_collect_start(level=RECORD_LEVEL_CE, addr_level=ADDR_LEVEL_CE)
    x = tl.load(x_ptr + offsets, mask=mask, other=0.0)
    y = tl.load(y_ptr + offsets, mask=mask, other=0.0)
    tl.store(out_ptr + offsets, x + y, mask=mask)
    ftl.debug_collect_end()
```

这段代码中有三项设计值得特别注意。第一，调试器只采集 `@triton.jit` 核函数内部被 `ftl.debug_collect_start` 与 `ftl.debug_collect_end` 夹住的那一段 Triton 语句（标记参数必须作为编译期常量 `tl.constexpr` 传入），未圈定的核内辅助代码与外层 PyTorch 算子均不产生记录，从而把设备缓冲开销严格限制在可疑代码段内。第二，`debugger.activate()` 必须在核函数首次即时编译前调用，这样编译器才会把记录逻辑织入生成的设备二进制码。第三，核函数执行并同步完成后，脚本既可以到 `output_dir` 目录直接阅读落盘报告，也可以在 Python 中调用 `debugger.take_exported_runs()`（取出运行元数据字典列表并清空内部队列；若想保留队列则用 `peek_exported_runs()`）以编程方式获取 `report_path`、`json_report_path`、`op_log_report_path` 等文件路径。

调试器的采集粒度与底层缓冲行为由以下核心参数共同控制。

| 参数名称 | 取值范围或默认值 | 含义与编译运行约束 |
| --- | --- | --- |
| `level` | `1`（默认）/ `2` | `1` 仅记录语句级统计摘要（元素数、`nan`/`inf`/`zero` 计数、均值、极值、L2 范数）；`2` 额外将完整张量值导出为 `.npy` |
| `addr_level` | `0` / `1`（默认）/ `2` | `0` 关闭地址采集；`1` 记录 `load`/`store` 首尾地址、步长、跨度与活跃通道数摘要；`2` 在 `level=2` 且指针可证时导出逐通道地址 `.npy` |
| `output_dir` | `/tmp/flagtree_debugger_manual` | 报告输出目录；设为 `None` 关闭文件导出，但开启 `level=2` 时严禁为 `None` |
| `record_capacity` | `1024` | 设备侧记录槽位上限；若报告中 `overflow_count > 0` 代表记录被截断，须调大重跑 |
| `export_mode` | `POST_KERNEL_EXPORT` | 默认核函数结束后统一拷回解码，协议亦支持流式导出 `STREAMING_EXPORT` |
| `export_on_error` / `export_raw_records` | `False` / `False` | 控制核函数异常时是否仍尝试导出，以及是否写出原始记录解码侧车文件 `_raw_records.txt` |
| `timeline` | `False` | 设备指令级时间戳开关（依赖特定芯片全局时钟寄存器，天数 BI-V150 路径默认关闭） |

为了防止开发者拿到看似成功、实则残缺不全的张量转储文件，编译器对 `level=2` 施加了三条硬性安全保护，即 `output_dir` 必须非空、目标张量与指针形状必须在编译期可静态确定且后端能够合法下降、运行期记录槽位严禁发生溢出（`overflow_count == 0`）；违反前两条会在编译期直接报错拦截。

### 步骤一 多级别采集运行与静态指针可证性对比

进入 `flagtree_debugger` 目录，通过环境变量依次在默认一级模式（采集数值摘要与地址摘要）、纯数值一级模式（关闭地址摘要使版面最紧凑）以及二级全量转储模式下运行主脚本（由于测试张量规模较小，每次运行仅需 6 至 9 秒）。

```bash
cd /root/flagprism-lab/flagtree_debugger
python3.12 exp_debugger_tianshu.py

FLAGTREE_DEBUGGER_RECORD_LEVEL=1 FLAGTREE_DEBUGGER_ADDR_LEVEL=0 python3.12 exp_debugger_tianshu.py
FLAGTREE_DEBUGGER_RECORD_LEVEL=2 FLAGTREE_DEBUGGER_ADDR_LEVEL=2 python3.12 exp_debugger_tianshu.py
```

查看 `/tmp/flagtree_debugger_tianshu/` 目录并用不折行模式浏览生成的报告文件。

```bash
ls -lh /tmp/flagtree_debugger_tianshu
less -S /tmp/flagtree_debugger_tianshu/exp_debugger_tianshu_vector_add_kernel_*_run1.txt
less -S /tmp/flagtree_debugger_tianshu/exp_debugger_tianshu_rmsnorm_kernel_*_run2.txt
```

在 `vector_add_kernel`（总长 4096，块大小 256，共 16 个并行程序实例）的一级报告中，每条语句下方都整齐列出了全部 16 个实例的数值统计与访存地址摘要，如下所示。

```text
statement: x = tl.load(x_ptr + offsets, mask=mask, other=0.0)
  [result x]:
    summary:
      element_count: [256 (U64), ...]
      nan_count    : [0 (U64), ...]
      zero_count   : [1 (U64), ...]
      mean         : [127.5 (F32), 383.5 (F32), 639.5 (F32), ...]
    address_summary(load from):
      status              : [complete, ...]
      first_addr          : [0x7dd504200000 (bufferId=1 name=arg0 offset=0 alignment_ok=true), ...]
      active_lane_count   : [256, ...]
      address_span_bytes  : [1024, ...]
      address_stride_bytes: [4, ...]
      address_pattern     : [contiguous, ...]
```

报告清晰地证实了 0 号实例从 16 字节对齐的起始地址连续读取了 256 个单精度浮点数（步长 4 字节、总跨度 1024 字节、均值为 $0$ 至 $255$ 的中点 $127.5$，且包含 1 个零元素 `x[0] = 0`）。

再对照阅读 `rmsnorm_kernel`（4 行输入，共 4 个实例）的报告，则会看到 `[result out]` 与存储端 `address_summary(store to)` 均明确标注为 `not captured`，同时文件头部的 `overflow_count` 严格为 `0`。结合前文第二节的指针分析图（图 3）就能立即明白其中的编译原理。CoreX 后端在 `TTIR` 向 `TTGIR` 下降期间，使用 64 位标量整数算术对形如 `tt.addptr(tt.splat(base), offsets)` 加前缀掩码的一维仿射指针链作静态连续性推导；而 `rmsnorm_kernel` 中的二维行偏移 `x_ptr + row * n_cols + cols` 掺入了运行期行号乘法，超出了当前静态可证模板集合。此时调试器严格恪守“只报告可证明事实、绝不伪造猜测地址”的原则，将其显式标为未捕获。

::: 小贴士
阅读调试报告与管理二级产物时有两条实用经验。第一，注意区分 `element_count` 与 `active_lane_count`，前者是源码语句中逻辑张量块的总宽度（如 `BLOCK_SIZE = 256`），后者是在边界掩码 `mask` 过滤之后真正发起内存读写的有效通道数，排查尾块越界时主要核对后者。第二，二级全量转储生成的文件数随语句数和网格实例数线性增长，仅 `vector_add` 一个 16 实例小核函数就会在 `_artifacts/` 目录下写出 241 个 `.npy` 文件（约 3.5 MB），因此对大型生产核函数切勿一上来全局开启二级转储，应始终遵循“先用一级锁定单条异常语句，再仅对该语句区间开启二级”的分层工作流。
:::

### 步骤二 一级摘要逐语句追踪 NaN 传播链

下面通过 `exp_catch_nan.py` 演练调试器最核心的实战场景，即在主机端只看到输出包含 `NaN` 时，如何一次性查清异常在核函数内部的完整演化链条。先精读该脚本中的缺陷核函数与测试输入构造。

```python
@triton.jit
def buggy_kernel(x_ptr, d_ptr, out_ptr, n, BLOCK_SIZE: tl.constexpr):
    offsets = tl.program_id(0) * BLOCK_SIZE + tl.arange(0, BLOCK_SIZE)
    mask = offsets < n

    ftl.debug_collect_start(level=1, addr_level=0)
    x = tl.load(x_ptr + offsets, mask=mask, other=0.0)
    d = tl.load(d_ptr + offsets, mask=mask, other=0.0)
    ratio = x / d
    root = tl.sqrt(ratio)
    tl.store(out_ptr + offsets, root, mask=mask)
    ftl.debug_collect_end()
```

在 `main()` 函数中，脚本构造了长度 `n = 16` 的等距输入向量 `x = torch.linspace(-4, 4, 16, device="cuda")` 与全 1 分母向量 `d = torch.ones(16, device="cuda")`，随后人为令 `d[3] = 0.0`。直接运行该脚本并查看生成的一级报告。

```bash
python3.12 exp_catch_nan.py
less /tmp/flagtree_debugger_nan/exp_catch_nan_buggy_kernel_*_run1.txt
```

主机端终端打印显示输出张量的前 8 个元素全变成了 `nan`（`host-side stats: nan = 8, inf = 0`），仅凭主机端结果完全看不出除零产生的无穷大去哪了、也看不出为何一个零分母会导致八个异常值。而打开报告中的语句记录部分，三条核心语句的统计摘要直接把故障演化过程完整摊开。

```text
statement: d = tl.load(d_ptr + offsets, mask=mask, other=0.0)
      zero_count   : [1 (U64)]      min: [0 (F32)]
statement: ratio = x / d
      inf_count    : [1 (U64)]      nan_count: [0 (U64)]   min: [-4 (F32)]
statement: root = tl.sqrt(ratio)
      nan_count    : [8 (U64)]      inf_count: [0 (U64)]
```

顺着这三行记录，核内的因果链条一目了然。第一步加载分母 `d` 时没有 `NaN` 或 `Inf`，但 `zero_count = 1` 提示潜伏了一个零元素；第二步执行 `ratio = x / d` 时，`inf_count` 跳变为 `1`（零分母触发除零），同时 `min = -4` 暴露出商向量中含有负数；第三步执行 `root = tl.sqrt(ratio)` 时，实数域开方把负有限数与负无穷大一并变成了 `NaN`，使 `nan_count` 跃升至 `8` 且 `inf_count` 归零。整条传播链与下一步的通道级对应关系如下图所示。

![buggy_kernel 核内异常演化链与两级定位配合机制。一级摘要仅凭几个整数计数器就把零分母、单处无穷大与八处 NaN 各自诞生的语句精确锁定，二级张量转储则进一步揭示每个通道上的具体数值成因。](fig/nan_chain.svg){width=96%}

查明存在“零分母相除”与“负数实数开方”两处独立隐患后，回到 Triton 核函数源码即可针对性地做完整修复，先用 `d_safe = tl.where(d == 0, 1.0, d)`（或加微小正数保护）消除除零，再用 `tl.sqrt(tl.maximum(ratio, 0.0))` 保证开方输入非负。

### 步骤三 二级张量转储精确定位异常通道与访存地址

为了进一步在通道粒度验证“究竟是哪 8 个通道变成了 `NaN`，以及那个无穷大落在几号通道”，我们将 `exp_catch_nan.py` 复制一份为 `exp_catch_nan_lv2.py`，开启二级全量数值与逐通道地址转储。

```bash
cp exp_catch_nan.py exp_catch_nan_lv2.py
```

用编辑器打开 `exp_catch_nan_lv2.py`，将输出目录、主机侧激活级别与核内采集标记三处同步改为二级（`level=2, addr_level=2`），修改后的关键配置如下所示。

```python
OUTPUT_DIR = Path("/tmp/flagtree_debugger_nan_lv2")

debugger.configure(output_dir=OUTPUT_DIR, record_capacity=2048,
                   export_raw_records=False)
debugger.activate(level=2, addr_level=2)

# 同时将 buggy_kernel 内部的采集起点标记同步改为二级
ftl.debug_collect_start(level=2, addr_level=2)
```

保存并运行 `exp_catch_nan_lv2.py`，随后查看新生成的 `_artifacts` 目录与索引文件 `tensor_index.json`。

```bash
python3.12 exp_catch_nan_lv2.py
ls -lh /tmp/flagtree_debugger_nan_lv2/*_artifacts/
```

在二级报告 `.txt` 的每条语句下方，会多出一行指向对应 `.npy` 数组的文件名字段（单实例核函数显示为 `full_value_file`，多实例核函数则显示为列表 `full_value_files`），同目录下的 `_op_log.txt` 与 `_artifacts/tensor_index.json` 也记录了算子编号到 `.npy` 文件的精确映射（此处 `op3` 为输入 `x` 的加载、`op7` 为除法结果 `ratio`、`op8` 为开方结果 `root`）。编写一个简短的分析脚本 `inspect_lanes.py` 读取这三个转储文件。

```python
import glob
import numpy as np

art_dir = sorted(glob.glob("/tmp/flagtree_debugger_nan_lv2/*_artifacts"))[-1]
root = np.load(glob.glob(f"{art_dir}/op8_inst0_*_value.npy")[0])
ratio = np.load(glob.glob(f"{art_dir}/op7_inst0_*_value.npy")[0])
addr = np.load(glob.glob(f"{art_dir}/op3_inst0_*_memory_address.npy")[0])

print("异常通道下标:", np.where(np.isnan(root))[0].tolist())
print("前 8 个通道的 ratio 值:", np.round(ratio[:8], 4).tolist())
print("前 8 个通道读取 x 的地址:", [hex(int(a)) for a in addr[:8]])
```

运行 `python3.12 inspect_lanes.py`，终端立即输出每个通道的精确真相。

```text
异常通道下标: [0, 1, 2, 3, 4, 5, 6, 7]
前 8 个通道的 ratio 值: [-4.0, -3.4667, -2.9333, -inf, -1.8667, -1.3333, -0.8, -0.2667]
前 8 个通道读取 x 的地址: ['0x7df2c4200000', '0x7df2c4200004', '0x7df2c4200008', ...]
```

可以看到，输入 `linspace(-4, 4, 16)` 的前 8 个通道（下标 `0` 至 `7`）取值均为负数，其中第 `3` 号通道恰好撞上 `d[3] = 0.0` 变为 `-inf`，其余 7 个通道保持负有限数，进入 `tl.sqrt` 后这 8 个通道一并产生 `NaN`；而逐通道源地址以严格的 `0x4`（4 字节）步长连续递增，证明访存寻址本身完全正常。至此，数值异常与访存异常的可能性在一次核查中被彻底厘清。

### 步骤四 报告自动汇总可视化与工具能力边界

当核函数包含数十条语句或需要跨多次实验快速比对数值演化趋势时，可以使用配套脚本 `flagprism_report_summary.py` 解析结构化 `.json` 报告，自动打印整张语句统计总表并生成双面板趋势图（上半幅为各语句 `nan` / `inf` / `zero` 计数柱状图，下半幅为 `min` / `max` / `mean` / `l2_norm` 随语句推进的折线图），再运行 `make_gap_charts_debugger.py` 生成调试器四张能力评估图。

```bash
python3 flagprism_report_summary.py \
  /tmp/flagtree_debugger_nan/exp_catch_nan_buggy_kernel_*_run1.json --plot
python3 make_gap_charts_debugger.py
```

汇总脚本会在终端底部自动标出结论行 `First statement showing inf: #8` 与 `First statement showing nan: #14`，并将趋势图保存至报告同目录下的 `*_summary.png`。

::: 小贴士
使用 `flagprism_report_summary.py` 时建议始终像上面一样显式传入目标 `.json` 文件路径。若不传路径参数，脚本默认在所有 `/tmp/flagtree_debugger_*` 目录中挑选修改时间最新的一份报告，做完步骤三之后默认选中的会变成二级转储报告而非步骤二的一级报告。此外，汇总表中的语句列直接展示 JSON 内部记录路径（如 `records_by_op[2].values[0].runtime`），阅读时按行序号对照同名 `.txt` 主报告即可对应回 Triton 源代码行；若遇不同版本字段结构变化导致解析表为空，可附加 `--dump` 参数检视原始 JSON 树结构。
:::

综合性能剖析与核内调试两部分的理论和实测，FlagPrism 在当前天数智芯 BI-V150 路径上的观测能力版图与工程边界汇总如下图所示。

![FlagPrism 在当前天数智芯 BI-V150 路径上的能力版图与工程边界。左侧为已成熟稳定、可直接支撑日常算子调优与排错的观测能力，右侧为受硬件私有计数器或静态指针分析范围约束的工程边界。](fig/boundaries.svg){width=94%}

## 综合复盘与核心思考问答

### 实验核心实测指标与理论公式对照

完成全部实操后，可对照下表复核本机测量结果与前文代码精读阶段的理论推导是否完全吻合。

| 观测维度与具体项目 | 理论推导或预期行为 | BI-V150 实测参考值 | 核心机理解读 |
| --- | --- | --- | --- |
| `vector_add` 单次理论流量 `bytes` | $2^{20} \times 4 \times 3 = 12\text{ MiB}$ | `12,582,912` 字节 | 两读一写共 3 个单精度张量，完全吻合 |
| `elementwise` 作用域总流量 `bytes` | $20 \times 12\text{ MiB} + 1 \times 12\text{ MiB}$ | `264,241,152` 字节 | 20 次核函数钩子注入与 1 次外层 `scope` 注入精确累加 |
| `rmsnorm` 单次理论流量 `bytes` | $2048 \times 1024 \times 4 \times 3 = 24\text{ MiB}$ | `25,165,824` 字节 | 整行驻留片上完成归约，消除片外中间读写 |
| `rmsnorm` 核内 `11:tt.load` 读取量 | $2048 \times 1024 \times 4 = 8\text{ MiB}$ | `8,388,608` 字节 | 中间表示层指令级访存字节分解精确生效 |
| 单次直跑主机发射耗时（无重放） | 微秒至亚毫秒级主机发射开销 | `0.321 ms` / `0.382 ms` | 反映无重放干扰的真实主机侧同步发射时长 |
| 20 轮 `ixKN` 重放累加发射耗时 | 多轮重放累加，归约核高于逐元素核 | `151.92 ms` / `123.51 ms` | 多轮硬件重放之和，仅作核间相对开销对比 |
| `vector_add` 一级访存地址摘要 | 一维仿射连续指针，步长 4 字节 | `contiguous`（步长 4 B，跨度 1024 B） | 编译期标量整数算术静态证明连续合并访存 |
| `rmsnorm` 存储端一级访存地址摘要 | 二维运行期行乘法偏移 | `not captured`（`overflow_count = 0`） | 超出当前一维静态可证模板，工具保守留空不猜测 |
| `buggy_kernel` 异常演化计数链 | 分母含零 $\to$ 除零无穷 $\to$ 负数开方 | `zero=1` $\to$ `inf=1` $\to$ `nan=8` | 一级摘要逐语句还原异常产生与扩散位置 |
| `buggy_kernel` 二级异常通道下标 | 前半段负数（0 至 7）含通道 3 除零 | `[0, 1, 2, 3, 4, 5, 6, 7]` | 二级 `.npy` 转储将故障精确锁定至具体通道与地址 |

### 核心原理与排错思考问答

1. **为什么 FlagPrism 要把编译期源码映射表留在主机侧，而不直接让核函数把源码行字符串写进显存缓冲区**。加速卡显存带宽与片上寄存器资源极为宝贵，且单条源码语句经 MLIR 下降后可能分裂或重排为多条底层指令；在编译期为语句分配紧凑整数编号并把文本元信息留在主机，设备端只需写入几个字节的编号与统计值，既将插桩对原核函数的扰动降至最低，又能在事后解码时准确还原经过编译优化的源码对应关系。
2. **为什么 Profiler 在天数智芯平台上需要用 `flagtree-profiler --ixkn` 从外部包裹启动，而 Debugger 直接运行 `python3.12` 即可**。天数底层的 `ixKN` 属于外部进程级硬件重放探针，必须在目标进程创建之初完成挂载才能拦截并重放设备核函数；而 Debugger 的记录指令在 FlagTree 即时编译核函数时已直接织入设备二进制码，并通过进程内隐藏参数传递显存缓冲区，无需外部进程介入。
3. **为什么 `.hatchet` 性能树里总有一半单元格显示为 `nan`**。因为报告同时承载了两条独立观测路径的结果，Python 侧 `profiler.scope` 与 `launch_metadata` 构建的语义标签树携带理论 `bytes`、`flops32` 与外层 `cpu_time`，而底层按核函数符号名构建的采集树携带 `host_launch_duration_ns` 与指令级读写字节，两棵子树并存于 `ROOT` 之下且不跨树混填指标。
4. **为什么不能把 `ixKN` 报告中的 `151.92 ms` 当作 `rmsnorm` 单次执行的真实延迟，外层 `47 s` 的 `cpu_time` 又代表什么**。为了搜集多组硬件事件，`ixKN` 会把拦截到的核函数重放数十次，报告中的百毫秒数字是全部重放轮次的累加发射时间，而 `47 s` 则是外层 `cpu_timed_scope` 在等待整段重放完成期间走过的挂钟总时间；测量单次真实耗时应查看无重放的直跑基准或使用专门的设备事件计时基准测试。
5. **在日常核函数调试中，应当如何配合使用 Debugger 的一级（Level 1）与二级（Level 2）模式**。应始终遵循由粗到细的两步法，先用开销极小的一级模式加上窄区间 `ftl.debug_collect_start/end` 检查每条语句的 `nan`/`inf`/`zero` 计数、极值与地址连续性摘要，把故障锁定到单条语句；仅在需要查明具体哪几个并行通道出错或核对单通道源地址时，再对该局部区间开启二级 `.npy` 转储并用 NumPy 检索，避免对大核函数盲目开启二级产生海量小文件。
6. **当报告中某条访存语句显示 `not captured` 时，应当如何区分“记录槽位溢出截断”与“静态指针可证性边界”**。首先检查报告头部的 `overflow_count` 字段；若 `overflow_count > 0`，说明设备侧记录缓冲区槽位不足导致数据被截断，调大 `debugger.configure(record_capacity=...)` 重跑即可；若 `overflow_count == 0`（如本实验的 `rmsnorm_kernel`），则说明该语句采用了含运行期乘法的二维或间接指针链，超出了当前后端编译期静态连续性证明范围，属于正常的保守留空。
