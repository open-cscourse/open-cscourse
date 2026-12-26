# FlagPrism 核函数剖析与调试实验指南

在通用人工智能计算与国产加速器软件栈中，使用 Triton 等块级核函数编程语言编写自定义算子之后，开发者通常紧接着面临两类最直接的工程问题。第一类是性能剖析问题，即当模型端到端耗时偏高时，如何确认究竟是哪一个核函数拖慢了整体进度、它在运行过程中搬运了多少字节数据。第二类是正确性与数值排错问题，即当核函数输出出现非数值（`NaN`）、无穷大（`Inf`）或精度偏差时，如何在成百上千个并行实例与通道中，把错误精确定位到产生异常的那一条核内语句乃至具体通道下标。

本实验独立于教材正文，围绕开源多芯片编译与工具生态 FlagTree（面向多种国产加速卡适配的 Triton 3.6 发行版）内置的 FlagPrism 工具集展开，在天数智芯（Iluvatar CoreX）BI-V150 加速卡上完成端到端的核函数性能剖析（Profiler）与核内语句级调试（Debugger）实操。本实验不仅覆盖标准操作流程，还结合真机实测系统梳理了跨芯片工具链在计数器映射、重放开销、双子树指标组织与静态指针证明等方面的真实工程边界。

![FlagPrism 双工具在天数智芯 BI-V150 平台上的工作机制对照。左侧 Profiler 依赖外部 CLI 在进程启动时挂载厂商 ixKN 重放探针并输出 Hatchet 性能树，右侧 Debugger 在 Triton 编译期直接向核函数插入采集逻辑，无需外部包裹即可按两级粒度定位数值与访存异常。](fig/workflow.svg){width=94%}

本实验配套的上游实验脚本与基准核函数托管于 FlagOS 开源课程仓库 `https://github.com/flagos-ai/OpenCourse`，对应路径为 `labs/modules/module-05/iluvatar-corex-bi-v150/FlagPrism`（包含 `flagtree_profiler/` 与 `flagtree_debugger/` 两个子目录，分别存放性能剖析脚本 `exp_profiler_tianshu.py`、`exp_basic_usage.py`、`make_gap_charts_profiler.py` 与调试排错脚本 `exp_debugger_tianshu.py`、`exp_catch_nan.py`、`flagprism_report_summary.py`、`make_gap_charts_debugger.py`）。全部命令在配备单张天数智芯 BI-V150 的容器环境中执行仅需约 15 分钟机器运行时间；若用于课堂教学或自学精读，建议预留 1.5 至 2 小时，将重心放在理解重放时间与单次发射时间的差异、双子树 `nan` 单元格的成因以及一级与二级调试报告的配合方法上。

在阅读脚本与日志前，还需先厘清三项贯穿全篇的平台约定。第一，`Iluvatar`、`iluvatar`、`CoreX` 与 `tianshu` 四个名称在命令行参数、目录名与底层日志中交替出现，均指向同一厂商“天数智芯”及其软件栈（实验卡型号为 `BI-V150`）。第二，天数智芯软件栈通过 CUDA 驱动兼容层接入 PyTorch，因此实验脚本中将张量放置在 `"cuda"` 设备并调用 `torch.cuda.synchronize()` 同步均属正常的兼容层复用。第三，FlagPrism 定位于跨芯片统一工具层，它与天数智芯自带的底层硬件探针 `ixKN` 属于上下游协同关系，即上层脚本按统一接口调用 `flagtree.profiler` 或 `flagtree.debugger`，底层由 FlagPrism 驱动 `ixKN` 完成硬件采集并将原始数据整理为可跨加速卡横向对比的统一报告。

::: 注意
在正式动手前，请先牢记本实验在天数智芯 BI-V150 平台上最容易引发误判的三项实测现象。第一，上游入门脚本 `exp_basic_usage.py`（步骤 P-2）直接用 Python 运行后生成的 `.hatchet` 文件只包含空根节点，对其调用 `flagtree-profiler-viewer` 必然触发 `IndexError` 崩溃，且该脚本无法与 `--ixkn` 命令行包裹器混用，因此 P-2 仅作接口演示，切勿在此耗费排错时间。第二，`flagtree-profiler --ixkn` 即使成功完成重放并完整写出性能文件，进程退出码依然固定为 `245`，判断成功与否只能依据终端输出的 `profile written out` 提示与生成的 `.hatchet` 文件，切勿在 `set -e` 脚本或自动化流程中依赖 `$?` 退出码。第三，性能查看器打印的每张指标表都有约一半单元格显示为 `nan`，这是脚本注入标签树与底层核函数采集树并存的正常结果。
:::

## 实验环境检查与软件安装

### 实验平台基线与代码准备

本实验运行于预装天数智芯 CoreX 软件栈的 Linux 容器环境（Ubuntu 24.04，内核 5.4，以 `root` 用户登录）。开始安装前，首先在终端核对加速卡状态、驱动工具链与 Python 环境是否满足以下基线要求。

| 检查项 | 实测基线配置与核验要点 |
| --- | --- |
| 加速卡与驱动（`ixsmi`） | 单张 `Iluvatar BI-V150`（32768 MiB 显存），IX-ML 4.4.0，CoreX 驱动 4.5.0 |
| 厂商剖析工具 | `/usr/local/corex/bin/` 下存在 `ixsmi`、`ixsys` 与底层重放采集器 `ixkn-cli` |
| Python 与深度学习库 | `/usr/local/bin/python3.12`（3.12.11），预装适配 CoreX 的 `torch 2.10.0+corex.4.5.0` |
| 预装科学计算包 | `numpy 1.26.4`（受 `/opt/pip/constraints.txt` 约束 `numpy < 2`）、`matplotlib 3.11.1`、`pandas 3.0.5` |
| 初始冲突检查 | 环境中不得残留社区版 `triton`；网络需可访问 `resource.flagos.net` 与常规 PyPI 镜像 |
| 关键环境变量 | 容器已默认导出 `COREX_VERSION=4.5.0`、`LD_LIBRARY_PATH=/usr/local/corex/lib64` 等路径 |

实验开始前，从上游仓库 `https://github.com/flagos-ai/OpenCourse` 获取 `labs/modules/module-05/iluvatar-corex-bi-v150/FlagPrism` 目录下的全部文件，将其放置在实验机的工作目录 `/root/flagprism-lab/` 中（确保该目录下直接包含 `flagtree_profiler/` 与 `flagtree_debugger/` 两个文件夹；外层模块的 `setup.sh` 与 `env_corex.sh` 无需执行）。

### 步骤 P-1 与 D-1 安装 FlagTree 与双工具核验

FlagPrism 的性能剖析器与调试器均打包在同一个定制版 FlagTree 安装包中。执行以下命令清理潜在的社区版 `triton` 并从 FlagOS 官方软件源安装适配天数智芯的 `flagtree` 轮子文件（约 360 MB，内网或高速镜像下约 15 秒完成）。

```bash
cd /root/flagprism-lab
python3 -m pip uninstall -y triton
RES="--index-url=https://resource.flagos.net/repository/flagos-pypi-hosted/simple"
python3.12 -m pip install flagtree===0.7.1a1+iluvatar3.6 $RES
```

安装完成后，依次执行以下六条核验命令，确认 Profiler 原生扩展、命令行工具、Debugger 运行时绑定、核内语言扩展模块以及内置 Triton 版本全部就绪。

```bash
python3.12 -c "import flagtree.profiler as p; print('profiler OK', p.__file__)"
python3.12 -c "import flagtree.profiler._native; print('native OK')"
which flagtree-profiler flagtree-profiler-viewer
python3.12 -c "import flagtree.debugger as d; print('debugger OK', d.__file__); print('available =', d.is_available())"
python3.12 -c "import flagtree.language as ftl; print('ftl OK')"
python3.12 -c "import triton; print(triton.__version__)"
```

正常情况下，终端应输出两个命令行工具路径 `/usr/local/bin/flagtree-profiler` 与 `/usr/local/bin/flagtree-profiler-viewer`，同时打印 `available = True`、`ftl OK` 以及内置 Triton 版本号 `3.6.0`。

如果安装核验出现异常，请重点排查两处常见问题。其一，若执行 `pip install` 时遗漏了 `$RES` 参数，`pip` 只会检索容器默认配置的阿里云镜像并报错找不到对应版本。其二，若 `import flagtree.debugger` 失败或 `d.is_available()` 返回 `False`，说明误装了不含运行时绑定的精简轮子，须严格按上述完整版本号 `0.7.1a1+iluvatar3.6` 重新安装。

## 第一部分 核函数性能剖析（Profiler）

### 步骤 P-2 剖析器工作原理、基础接口演示与平台限制

FlagPrism Profiler 主要通过三项机制把底层核函数耗时与上层代码结构关联起来。第一项是代码区段打标机制，支持两种模式，其一是 `python` 模式，自动按调用该核函数的源文件、函数名与行号生成标签；其二是本实验主脚本采用的 `shadow` 模式，由开发者在 Python 侧通过 `with profiler.scope("elementwise")` 等上下文语句手工圈定功能模块。第二项是理论数据注入机制，由于硬件探针只测量实际耗时而不了解算子的数学定义，脚本可通过 `hook="triton"` 在核函数发射前配合 `launch_metadata` 注入理论访存字节数（`bytes`）与浮点运算次数（`flops32`），以便对照实测数据评估硬件利用率。第三项是底层采集后端机制，天数智芯使用的 `ixKN` 探针必须在目标进程启动瞬间完成挂载，无法仅靠脚本运行中途调用 `profiler.start()` 激活，因此正式测量必须通过外部命令行工具 `flagtree-profiler --ixkn` 包裹启动。

除上述基于 `scope` 的标注写法外，官方文档还提供了 `exp_basic_usage.py` 演示另外两种基础会话接口。第一种是整函数包裹剖析 `profiler.profile(func, name=..., context=...)(args)`（当前版本调用后直接返回被测函数的输出张量）；第二种是分段启停剖析，依次调用 `start`、`deactivate`（暂停跳过中间段）、`activate`（恢复统计）与 `finalize`（结束写出），例如脚本内连续执行 15 次向量加法并跳过中间 5 次，设计预期为仅统计首尾共 10 次。由于天数智芯后端不允许同时开启两个会话，脚本在第一种用法末尾显式调用了 `finalize` 后再启动第二种用法。

```bash
cd /root/flagprism-lab/flagtree_profiler
python3.12 exp_basic_usage.py
```

脚本约 7 秒运行完毕，终端会正常打印两段用法完成提示，并在当前目录下为每种用法生成 `.hatchet`、`.meta.json`、`.timeline.json` 与 `.vendor.json` 四个文件。

需要特别说明的是，上游原始文档在此处会引导读者用 `flagtree-profiler-viewer` 打开 `basic_profile_fn.hatchet` 与 `basic_region.hatchet` 验证跳过中间段是否生效。在天数智芯 BI-V150 路径上，这两条查看命令必然触发 `viewer.py` 中的 `IndexError`（从空列表弹出元素失败）。直接检查生成的 JSON 文件即可看清原因，其中 `.hatchet` 仅包含一个没有任何子节点与指标的空 `ROOT` 节点，而 `.vendor.json` 中的降级原因字段明确指出天数智芯的 `ixKN` 属于外部进程级采集器，必须通过 `flagtree-profiler --ixkn` 包裹启动才能拿到设备侧数据。然而若尝试用 `flagtree-profiler --ixkn` 包裹 `exp_basic_usage.py`，由于脚本内部的 `profiler.profile()` 会开启独立会话，又会与命令行包裹器的单会话限制冲突并报错中止（即使删去第二段区域剖析与末尾 `finalize()` 调用亦然）。因此，步骤 P-2 的正确处理方式是理解打标原理并通过终端输出熟悉两种 Python 接口语义，不对其生成文件调用查看器，直接进入步骤 P-3 获取真实性能数据。

### 步骤 P-3 运行正式剖析实验与重放采集

正式实验脚本 `exp_profiler_tianshu.py` 包含两个典型的 Triton 核函数，一个是典型的访存带宽受限算子 `vector_add`（向量逐元素加法），另一个是包含归约求和与平方根运算的 `rmsnorm`（均方根归一化）。

建议先用普通 Python 直接运行一次，既验证核函数能否顺利完成即时编译（JIT），又留存一份未经多次重放的单次发射基准文件供后续对比。

```bash
cd /root/flagprism-lab/flagtree_profiler
python3.12 exp_profiler_tianshu.py
cp prof_tianshu.hatchet prof_tianshu_direct.hatchet
```

首次运行耗时约 75 秒，绝大部分时间消耗在首次 Triton 核函数编译上，期间终端没有任何输出，请耐心等待直至打印出 `profile written out` 提示行。注意先将生成的 `prof_tianshu.hatchet` 备份为 `prof_tianshu_direct.hatchet`，防止被下一步覆盖。

随后使用 `flagtree-profiler --ixkn` 启动挂载厂商 `ixkn-cli` 探针的正式重放测量。该命令既可按最简形式运行（耗时约 82 秒，触发 48 轮核函数重放），也可附加范围控制参数精确限定采集设备与重放次数（耗时约 81 秒，精确执行 20 轮重放，下文实测数据均取自这一受控命令）。

```bash
# 最简形式（不限制重放次数）
flagtree-profiler --ixkn -b iluvatar -c shadow -k triton -n prof_tianshu exp_profiler_tianshu.py

# 推荐的受控形式（跳过前 2 次预热发射，仅重放测量 20 次并导出底层报告）
flagtree-profiler --ixkn -b iluvatar -c shadow -k triton -n prof_tianshu \
  --ixkn-devices 0 --ixkn-section all --ixkn-launch-skip 2 --ixkn-launch-count 20 \
  --ixkn-export-profile prof_tianshu.ixkn exp_profiler_tianshu.py
```

命令中各核心参数的作用汇总如下表所示。

| 参数选项 | 功能说明 |
| --- | --- |
| `--ixkn` | 启用天数智芯 `ixKN` 外部进程硬件重放探针（天数平台必选） |
| `-b iluvatar` | 指定后端类型（填写 `iluvatar`、`tianshu` 或 `corex` 等价，日志内部统一转为 `tianshu`） |
| `-c shadow` | 选用 `shadow` 语义打标模式，与脚本内的 `profiler.scope(...)` 对应 |
| `-k triton` | 开启 Triton 核函数钩子，使脚本注入的 `bytes` 与 `flops32` 理论指标生效 |
| `-n prof_tianshu` | 指定输出文件前缀，生成 `prof_tianshu.hatchet` 等系列结果文件 |
| `--ixkn-devices 0` / `--ixkn-section all` | 限定仅采集 0 号加速卡，并开启当前后端支持的全部指标组 |
| `--ixkn-launch-skip 2` / `--ixkn-launch-count 20` | 跳过前 2 次预热核函数发射，随后至多采集 20 次发射以缩短等待时间 |
| `--ixkn-export-profile prof_tianshu.ixkn` | 导出 `ixKN` 原始重放数据文件（实际落盘自动附加 `.ixkn-rep` 后缀） |

观察终端日志与目录产物时，需要准确辨别以下四项工程细节。第一，命令成功结束后进程退出码为 `245`，只要看到末尾输出 `profile written out` 且生成的 `prof_tianshu.hatchet` 非空即代表剖析成功。第二，重放日志开头出现的两个带有极长 C++ 模板名的核函数来自 PyTorch 生成随机输入张量的 `torch.randn`，属于前置数据准备步骤。第三，日志中会打印一条关于主机锁页内存（`HOST MEMORY`）可能导致核函数重放异常的警告，这正是当前路径无法读取加速卡内部硬件计时器、仅保留主机侧发射耗时的直接原因。第四，参数 `--ixkn-export-profile prof_tianshu.ixkn` 实际落盘的文件名带有固定后缀，即 `prof_tianshu.ixkn.ixkn-rep`（约 127 至 221 KB）。若机器负载较高导致运行缓慢，可先将 `--ixkn-launch-count` 调小为 `4` 快速走通流程。

### 步骤 P-4 至 P-6 安装查看器与解读双树性能数据

生成的 `.hatchet` 文件采用劳伦斯利弗莫尔国家实验室开源的 Hatchet 层次化性能树格式。首次查看前需安装 `llnl-hatchet` 依赖包（耗时约 1 分钟）。

```bash
pip install llnl-hatchet
```

安装过程中，`pip` 会将容器预装的 `pandas` 从 `3.0.5` 降级至 `2.3.3`，并打印一条 `torchdebug` 版本依赖冲突警告；本实验全程不涉及 `torchdebug`，该警告可安全忽略。

安装完成后，按顺序执行以下查询命令，先复现直接套用英伟达指标名的常见错误，再查询本平台真实支持的指标清单与具体数值。

```bash
# 故意复现常见错误（当前平台不存在名为 time 的指标，会抛出 RuntimeError）
flagtree-profiler-viewer -m time/ns prof_tianshu.hatchet

# 第一步永远是先列出当前文件内真实可用的全部指标名称
flagtree-profiler-viewer --list prof_tianshu.hatchet

# 查询主机侧核函数发射耗时与脚本记录的 CPU 耗时，并按数值排序
flagtree-profiler-viewer -m flagtree.ir.host_launch_duration_ns,cpu_time/ns prof_tianshu.hatchet --print-sorted

# 查询脚本显式注入的理论访存字节数与单精度浮点运算次数
flagtree-profiler-viewer -m bytes,flops32 prof_tianshu.hatchet --print-sorted

# 按名称过滤仅查看与 rmsnorm 相关的节点（更多命令行选项可通过 -h 查看）
flagtree-profiler-viewer -m flagtree.ir.host_launch_duration_ns prof_tianshu.hatchet -i "rmsnorm"
```

阅读查看器输出时，每个指标名后方会标注该指标在调用树上的聚合语义后缀。标注 `(inc)`（或无后缀）代表包含性指标，即子节点数值可向上累加至父节点（如发射耗时与字节数）；标注 `(exc)` 代表排他性指标，仅统计当前节点自身而不向上累加以免重复计算（如 `cpu_time`）；标注 `(pty)` 则代表静态属性字段（如设备编号 `device_id`），同样不参与累加。在 BI-V150 实测中，`--list` 共列出 19 项包含性指标（除性能与访存指标外，还预留了若干 `flagtree.internal.*` 内部字段）和 1 项排他性指标 `cpu_time`。

阅读上述两条核心查询输出的树状表时，所有初学者都会注意到同一现象，即无论查哪一组指标，树中总有一半节点显示为 `nan`。其底层成因如下图所示。

![prof_tianshu.hatchet 内部的双子树结构。脚本侧语义标签树与底层核函数重放树共同挂载在 ROOT 下却互不合并，各自只携带自身来源的指标列，致使另一棵子树在查询时显示为 nan。](fig/profiler_trees.svg){width=94%}

结合实测数字，还需要重点看清三组关键对比，这也是课堂上最值得深入讨论的剖析结论。

1. **重放累加耗时与真实单次发射耗时的区别**。在 20 轮 `ixKN` 重放生成的 `prof_tianshu.hatchet` 中，`rmsnorm_kernel` 与 `vector_add_kernel` 的 `host_launch_duration_ns` 分别高达约 `1.519e8 ns`（`151.92 ms`）和 `1.235e8 ns`（`123.51 ms`），根节点总计 `275.43 ms`；而在步骤 P-3 事先备份的直跑文件 `prof_tianshu_direct.hatchet` 上执行同样查询，两者的真实单次发射耗时其实只有 `320,656 ns`（`0.32 ms`）与 `381,527 ns`（`0.38 ms`）。原因在于 `ixKN` 为了采集硬件事件将每个核函数反复重放了数十次，报告中的数值是所有重放轮次的累加值，绝不能直接当作单次核函数执行速度引用；同理，`rmsnorm_host` 上显示的 `47.05 s`（直跑为 `45.30 s`）`cpu_time` 统计的是整个外层测试区段的挂钟时间，不能直接当作主机 CPU 的算术耗时。

```bash
# 对比无 ixKN 重放的真实单次主机发射耗时，以及查看核内指令级读写字节分解
flagtree-profiler-viewer -m flagtree.ir.host_launch_duration_ns,cpu_time/ns prof_tianshu_direct.hatchet --print-sorted
flagtree-profiler-viewer -m flagtree.ir.memory_read_bytes,flagtree.ir.memory_write_bytes prof_tianshu.hatchet
```

2. **理论注入字节数与核内指令访存分解的印证**。在 `bytes` 与 `flops32` 查询中，单次 `vector_add` 的理论访存量为 `12,582,912` 字节（三个百万元素单精度张量共 $3 \times 2^{20} \times 4 = 12\text{ MiB}$），20 次循环加标签累计 `264,241,152` 字节；单次 `rmsnorm` 为 `25,165,824` 字节。而在第二条指令级访存查询中，展开 `rmsnorm_kernel` 可以看到 `11:tt.load` 与 `13:tt.reduce` 等 Triton 中间表示（IR）指令子节点，其中 `tt.load` 准确记录了读取字节数（`8,388,608` 字节），但所有指令子节点的耗时均为 `nan`。换言之，当前平台支持**指令级访存量分解**，尚不支持指令级耗时分解。

3. **直跑模式无法令耗时落回语义标签树**。无论采用 `--ixkn` 重放还是普通 `python3.12` 直跑，耗时指标始终只挂在 `*_kernel` 子树上，永远不会自动合并到 `elementwise` 或 `normalization` 语义标签节点上。

### 步骤 P-7 生成预期与实测能力对比图

第一部分最后一步运行辅助绘图脚本，生成四张反映跨平台剖析器预期目标与当前实测落差的对比图表。

```bash
python3 make_gap_charts_profiler.py
```

脚本约 5 秒即可生成四张对比图，其中 `gap_1_radar.png` 用雷达图对比预期与实测各维度能力（`cpu_time` 掺入重放耗时以及耗时未挂上语义标签两项明显内凹），`gap_2_injected.png` 验证脚本注入的理论字节与运算量和公式计算完全等高零偏差，`gap_3_duration.png` 对比两个核函数的主机侧重放累加发射耗时，`gap_4_availability.png` 则以矩阵列出卡内真实执行时间、带宽利用率、占用率、硬件指令数四项英伟达私有计数器在当前路径上缺失（NO），而发射耗时、指令访存分解、读写字节、CPU 挂钟时间与理论值注入五项已完整就绪（YES）。容器已预装 `matplotlib` 与 `numpy`，且脚本自带英文字体回退逻辑，因此不会出现中文方块乱码。阅读图表时需注意，脚本内部绘制的是脚本作者预先硬编码的某次历史运行数值（例如图 3 标注为 `152.7 ms` 与 `124.4 ms`），不动态读取你刚刚生成的 `.hatchet` 文件，与本次实测值（`151.92 ms` 与 `123.51 ms`）在百分之一误差范围内吻合（上游文档曾设想通过 `--replay-mode application` 获取卡内时间，但当前 `flagtree-profiler` 命令行并未暴露该透传参数）。

## 第二部分 核函数数值与访存调试（Debugger）

### 步骤 D-2 调试器工作原理、采集级别与配置参考

传统 CPU 调试器依赖断点与单步停机，而在成百上千条通道并发执行的加速卡核函数内部，标准 `print` 与交互式单步往往难以介入。FlagPrism Debugger 采用“核内定向插桩加事后结构化导出”的工作方式，在核函数执行期间自动记录被标记语句的计算结果与读写内存地址，运行结束后导出完整报告供逐行核对。

这套机制在代码上由主机 Python 侧与设备核函数侧分工配合。主机侧通过 `import flagtree.debugger as debugger` 负责全局配置（`configure`）、开启采集管线（`activate`，必须在待调试核函数首次编译前调用）、关闭管线（`deactivate`）以及读取导出报告；核函数侧则通过 `import flagtree.language as ftl`，在 `@triton.jit` 函数内部用 `ftl.debug_collect_start(level=..., addr_level=...)` 与 `ftl.debug_collect_end()` 精确圈定需要采集的语句区间（未圈定的核内代码与外部 PyTorch 算子均不记录）。在天数智芯、昇腾等后端上，激活调试器后编译器仅向显式声明支持调试隐藏参数的核函数追加一个隐藏控制指针（`debug_launch_hidden_arg=True`），不会破坏其他普通核函数的启动调用约定。

调试器的采集开销与信息详略由数值级别 `level`（环境变量 `FLAGTREE_DEBUGGER_RECORD_LEVEL`）和地址级别 `addr_level`（环境变量 `FLAGTREE_DEBUGGER_ADDR_LEVEL`）两个旋钮共同控制，`debugger.configure(...)` 则负责管理底层缓冲区容量与导出行为，核心参数汇总如下表所示。

| 配置类别与参数名 | 取值或默认值 | 作用与工程约束 |
| --- | --- | --- |
| `level`（数值采集级别） | `1`（默认）/ `2` | `1` 仅采集每条语句的统计摘要（元素数、`nan`/`inf`/`zero` 计数、均值、极值、L2 范数）；`2` 额外将完整张量数值转储为 `.npy` 文件 |
| `addr_level`（地址采集级别） | `0` / `1`（默认）/ `2` | `0` 不采地址；`1` 采集 `load`/`store` 首尾地址、步长、跨度、活跃通道数与连续性模式摘要；`2` 在 `level=2` 且后端可证时额外转储每通道完整地址 `.npy` |
| `output_dir` | `/tmp/flagtree_debugger_manual` | 报告落盘目录；设为 `None` 可关闭自动落盘，但 `level=2` 下严禁为 `None` |
| `record_capacity` | `1024` | 设备侧记录槽位上限；若报告中 `overflow_count` 非零说明槽位不足被截断，须调大重跑 |
| `export_mode` | `POST_KERNEL_EXPORT` | 默认核函数结束后导出，亦支持流式导出 `STREAMING_EXPORT` |
| `export_on_error` / `export_raw_records` | `False` / `False` | 控制核函数报错后是否仍尝试导出，以及是否额外写出解码后的原始记录侧车文件 `_raw_records.txt` |
| `timeline` | `False` | 设备指令时间戳时间线开关（当前仅在英伟达与昇腾路径生效，天数 BI-V150 路径暂未启用） |

日常排错应始终从默认的 `level=1, addr_level=1` 起步，仅在锁定可疑语句后需要对单个通道核查具体数值或地址时再升至 `level=2`。需要注意，开启 `level=2` 受到三条编译期与运行时硬约束保护，即 `output_dir` 不能为空、目标语句的张量形状与指针模式必须在编译期可确定且后端可合法下降、且设备记录缓冲区不得发生溢出（`overflow_count == 0`）；违反前两条会在编译期直接报错中止，避免生成看似成功实则残缺的误导性报告。

### 步骤 D-3 至 D-4 多级别调试运行、报告文件体系与访存边界

理解上述机制后，进入 `flagtree_debugger` 目录，依次在三种采集级别组合下直接用普通 `python3.12` 运行主实验脚本 `exp_debugger_tianshu.py`（无需外部 CLI 包裹，每次仅需 6 至 9 秒）。

```bash
cd /root/flagprism-lab/flagtree_debugger
python3.12 exp_debugger_tianshu.py

FLAGTREE_DEBUGGER_RECORD_LEVEL=1 FLAGTREE_DEBUGGER_ADDR_LEVEL=0 python3.12 exp_debugger_tianshu.py
FLAGTREE_DEBUGGER_RECORD_LEVEL=2 FLAGTREE_DEBUGGER_ADDR_LEVEL=2 python3.12 exp_debugger_tianshu.py
```

这组命令通过两个核心参数控制插桩粒度。`RECORD_LEVEL` 控制数值采集深度，取 `1` 时仅按语句汇总元素个数、零值/无穷大/非数值计数以及均值、极值和 L2 范数；取 `2` 时还会把每条语句在每个并行实例上的完整张量数值写成独立的 `.npy` 文件（仅 `vector_add` 一个小核函数就会生成 241 个 `.npy` 文件、占用约 3.5 MB，因此日常排错应默认使用一级，仅在需要精确到单个通道时临时开启二级）。`ADDR_LEVEL` 控制访存地址采集深度，取 `0` 关闭地址统计，取 `1` 输出每个实例的首地址、对齐状态、活跃通道数、地址跨度与连续性模式摘要，取 `2` 则将每个通道的实际访存地址也转储为 `.npy` 数组。

默认运行会在 `/tmp/flagtree_debugger_tianshu/` 下为 `vector_add_kernel`（`run1`）与 `rmsnorm_kernel`（`run2`）按“脚本名_核函数名_时间戳_运行序号”的命名规则产出一套报告文件，包含按 Triton 源码语句组织、适合人工阅读的主报告 `.txt`（日常排错首选）、供脚本批处理的同结构 `.json`、按底层 MLIR `op_id` 组织且附带数据类型与对齐等丰富静态元信息的 `_op_log.txt` / `_op_log.json`（开启 `export_raw_records=True` 时还会生成 `_raw_records.txt`，二级模式下额外生成 `_artifacts/` 目录）。若希望在 Python 程序内直接获取报告路径与元信息，也可调用 `debugger.peek_exported_runs()`（查看不清空）、`debugger.take_exported_runs()`（取出并清空，主脚本采用此方式）或 `debugger.clear_exported_runs()`，返回的每条运行字典中直接包含 `report_path`、`json_report_path`、`op_log_report_path` 以及二级模式下的 `full_dump_artifact_dir` 与 `full_dump_index_path`。执行以下命令对比两份一级主报告的内容。

```bash
ls -la /tmp/flagtree_debugger_tianshu
grep -c address_summary /tmp/flagtree_debugger_tianshu/exp_debugger_tianshu_vector_add_kernel_*_run1.txt
head -90 /tmp/flagtree_debugger_tianshu/exp_debugger_tianshu_rmsnorm_kernel_*_run2.txt
```

两份报告的对比鲜明地展示了静态指针证明的工程边界。在 `vector_add`（网格规模 `4096 / 256 = 16` 个程序实例）报告中，每条 `tl.load` 与 `tl.store` 都给出了完整的 16 实例统计列表与 `address_summary`，清晰显示 `active_lane_count` 为 `256`、`address_span_bytes` 为 `1024`、`address_stride_bytes` 为 `4`、`address_pattern` 为 `contiguous`（连续合并访存）（由于每行包含 16 个实例条目，阅读时建议关闭编辑器的自动换行）。然而在 `rmsnorm`（4 个实例）报告中，`[result x]` 没有统计摘要，`[result out]` 与存储地址摘要均显示为 `not captured`（未捕获），同时缓冲区溢出计数 `overflow_count` 严格为 `0`。这种现象源于静态分析边界，`rmsnorm` 使用的二维行偏移指针链 `x_ptr + row * n_cols + cols` 超出了当前天数智芯后端能够静态证明连续性的指针模式集合，工具遵循保守设计直接标记为未捕获，拒绝输出未经证明的猜测值。

### 步骤 D-5 一级报告逐语句锁定 NaN 起源

接下来运行专门构造了数值缺陷的 `exp_catch_nan.py`，体验如何用一级报告在数秒内把主机端观察到的 `NaN` 定位到核函数内部的具体语句。

```bash
cd /root/flagprism-lab/flagtree_debugger
python3.12 exp_catch_nan.py
grep -n -A12 "statement:" /tmp/flagtree_debugger_nan/exp_catch_nan_buggy_kernel_*_run1.txt
```

主机端输出显示结果张量前 8 个元素全为 `nan`（`nan = 8, inf = 0`）。此时如果只看主机端输出，开发者无法分辨究竟是输入脏数据、除法溢出还是后续超越函数越界。查看一级报告提取出的各语句摘要，三条关键语句构成的因果链一目了然。

1. 分母加载语句 `d = tl.load(d_ptr + offsets, mask=mask, other=0.0)` 的统计显示 `zero_count` 为 `1`、`min` 为 `0`、`nan_count` 与 `inf_count` 均为 `0`，说明输入不含 `NaN`，但分母中潜伏了一个零元素。
2. 除法语句 `ratio = x / d` 的统计显示 `inf_count` 从 `0` 跳变为 `1`、`nan_count` 仍为 `0`、`min` 为 `-4`，说明除零操作在此处产生了一个无穷大值，但尚未产生 `NaN`。
3. 开方语句 `root = tl.sqrt(ratio)` 的统计显示 `nan_count` 瞬间变为 `8`、`inf_count` 归零，说明全部 8 个 `NaN` 均诞生于这一条开方语句（本步骤默认设置 `addr_level=0`，因此报告中不含地址段落属于预期行为）。查明这两处根因后，回到核函数源码只需同时加上分母零值保护 `d_safe = tl.where(d == 0, 1.0, d)` 与非负截断保护 `tl.sqrt(tl.maximum(ratio, 0.0))`，即可彻底修复该核函数的数值缺陷。

![Debugger 在 buggy_kernel 上捕获的异常演化链与两级定位配合。一级统计先以极低开销查明零分母、单处无穷大与八处 NaN 各自出现的精确语句，二级转储再揭开为何一处除零最终演变为八个通道的 NaN。](fig/nan_chain.svg){width=96%}

### 步骤 D-6 二级转储精确定位出错通道与内存地址

一级报告引出了一个耐人寻味的疑问，既然 `ratio = x / d` 只产生了 1 个无穷大，为何紧接着 `tl.sqrt(ratio)` 会一下子冒出 8 个 `NaN`？要彻底看清每个通道（lane）的具体数值，只需将采集级别提升至二级（`level=2, addr_level=2`）。

由于 `exp_catch_nan.py` 在源码里硬编码了一级参数，执行以下脚本生成一份开启二级数值与地址转储的副本 `exp_catch_nan_lv2.py` 并运行。

```bash
cd /root/flagprism-lab/flagtree_debugger
python3 - <<'EOF'
s = open("exp_catch_nan.py").read()
s = s.replace('OUTPUT_DIR = Path("/tmp/flagtree_debugger_nan")', 'OUTPUT_DIR = Path("/tmp/flagtree_debugger_nan_lv2")')
s = s.replace("debugger.activate(level=1, addr_level=0)", "debugger.activate(level=2, addr_level=2)")
s = s.replace("ftl.debug_collect_start(level=1, addr_level=0)", "ftl.debug_collect_start(level=2, addr_level=2)")
open("exp_catch_nan_lv2.py", "w").write(s)
EOF
python3.12 exp_catch_nan_lv2.py
```

运行后，目录 `/tmp/flagtree_debugger_nan_lv2/` 下会新增一个以 `_artifacts` 结尾的文件夹，内含 `tensor_index.json` 索引及各语句转储的 `.npy` 文件（结合同目录下的 `_op_log.txt` 可查得 `op3` 对应输入 `x` 的加载、`op7` 对应 `ratio = x / d`、`op8` 对应 `root = tl.sqrt(ratio)`；注意单实例核函数报告字段名为单数 `full_value_file`，多实例核函数则为复数 `full_value_files`）。使用以下 Python 片段直接读取这些 `.npy` 文件（请将目录路径替换为本机实际生成的时间戳目录，或用 `glob` 自动匹配）。

```bash
python3 -I - <<'EOF'
import glob, numpy as np
art = sorted(glob.glob("/tmp/flagtree_debugger_nan_lv2/*_artifacts"))[-1] + "/"
root = np.load(glob.glob(art + "op8_inst0_*_value.npy")[0])
ratio = np.load(glob.glob(art + "op7_inst0_*_value.npy")[0])
addr = np.load(glob.glob(art + "op3_inst0_*_memory_address.npy")[0])
print("bad lane indices:", np.where(np.isnan(root))[0].tolist())
print("bad value count:", int(np.isnan(root).sum()))
print("ratio:", ratio.tolist())
print("x load per-lane addresses (first 8):", [hex(int(a)) for a in addr[:8]])
EOF
```

实测输出立刻解开了前面的疑问。出错通道下标精确为 `[0, 1, 2, 3, 4, 5, 6, 7]` 共 8 个通道；打印出的 `ratio` 数组前 8 项依次为 `[-4.0, -3.4667, -2.9333, -inf, -1.8667, -1.3333, -0.8000, -0.2667]`。原来分子 `x` 取自区间 `[-4, 4]` 上的 16 个等距点，其前半段（通道 0 至 7）本身就是负数，其中第 3 号通道恰好遇到 `d[3] = 0` 变成 `-inf`，其余 7 个通道则是负有限数；当这 8 个值送入实数域开方函数 `tl.sqrt` 时，7 个负有限数与 1 个 `-inf` 全部变为 `NaN`。同时打印出的前 8 个通道十六进制访存地址呈严格的 4 字节步长递增（如 `0x...000`、`0x...004`、`0x...008`），直观印证了单精度张量的连续通道映射。

### 步骤 D-7 至 D-9 报告自动汇总可视化与工具能力边界

最后体验辅助汇总脚本 `flagprism_report_summary.py` 与调试器能力边界对比图生成脚本。

```bash
cd /root/flagprism-lab/flagtree_debugger
RPT=$(ls /tmp/flagtree_debugger_nan/exp_catch_nan_buggy_kernel_*_run1.json | tail -1)
python3 flagprism_report_summary.py "$RPT" --plot
python3 make_gap_charts_debugger.py
```

使用 `flagprism_report_summary.py` 时有两处实用经验。第一，如果不传路径参数，脚本默认扫描所有 `/tmp/flagtree_debugger_*` 目录并挑出时间最新的一份报告；刚刚跑完步骤 D-6 后，最新报告会变成二级目录里的文件，因此务必像上面一样显式传入目标 `.json` 路径（若遇到不同版本字段层级变动导致表格为空，可附加 `--dump` 参数查看脚本实际解析到的 JSON 结构）。第二，汇总表里的语句列打印的是 JSON 内部字段路径（如 `#8 records_by_op[2].values[0].runtime` 与 `#14 records_by_op[3].values[0].runtime`），并未直接回填 Triton 源代码行文本，需按序号对照同名的 `.txt` 报告阅读。

步骤 D-8 与 D-9 的分析与四张图表（`gap_1_radar.png` 能力雷达图、`gap_2_nan_chain.png` 异常传播柱状图、`gap_3_levels.png` 一二级开销与粒度对比图、`gap_4_availability.png` 能力热力表）完整刻画了调试器在当前天数智芯 CoreX 路径上的六项工程边界。除前文已实测验证的“地址摘要与二级逐通道地址仅覆盖编译期可证连续指针链（源自 CoreX `TTIR` 到 `TTGIR` 转换限制）”以及“除零、负数开方与长链累积漂移仍需人工结合摘要判读（当前自动精度诊断仅覆盖 `fp16`/`bf16`/`fp32` 直接截断扩展转换 `precision_conversion`）”之外，还包括设备指令时间线 `timeline=True` 暂未启用、隐藏控制指针 ABI 尚不穿透签名无法安全改写的任意辅助子函数调用图，以及报告暂不直接输出线程束编号（`warp id`）与异常通道自动聚类结论。核心可用能力与边界对照如下图所示。

![FlagPrism 在天数智芯 BI-V150 路径上的可用能力与工程边界汇总。左侧为已完整跑通并可直接用于生产排错的特性，右侧为受硬件计数器或静态指针证明限制而需特别留意的边界。](fig/boundaries.svg){width=94%}

## 常见问题与实测对照附录

### 实验实测核心数据速查表

下表汇总了天数智芯 BI-V150 实验容器上的关键实测指标，供读者核对本人运行结果是否落在正常区间。

| 测量项目 | 上游参考值 | BI-V150 真机实测值 | 核对结论 |
| --- | --- | --- | --- |
| `rmsnorm_kernel` 重放累加发射耗时（20 轮 ixKN） | 约 153 ms | 151.92 ms（`1.519e8 ns`） | 吻合（偏差小于 1%） |
| `vector_add_kernel` 重放累加发射耗时（20 轮 ixKN） | 约 124 ms | 123.51 ms（`1.235e8 ns`） | 吻合（偏差小于 1%） |
| 无 ixKN 直跑单次发射耗时（`rmsnorm` / `vector_add`） | 未单列 | 0.321 ms / 0.382 ms | 反映真实单次主机发射开销 |
| `rmsnorm_host` 外层区段 `cpu_time` | 约 45 s | 47.05 s（ixKN）/ 45.30 s（直跑） | 实为外层区段挂钟耗时 |
| 单次理论访存字节 `bytes`（`vector_add` / `rmsnorm`） | 12,582,912 / 25,165,824 | 12,582,912 / 25,165,824 | 字节级完全一致 |
| 查看器 `--list` 可见指标数量 | 摘录约 9 项 | 19 项包含性指标与 1 项排他性指标 | 以 `--list` 实际输出为准 |
| Debugger D-5 三步异常计数（`zero` / `inf` / `nan`） | 1 / 1 / 8 | 1 / 1 / 8 | 完全一致 |
| Debugger D-6 异常通道下标列表 | 0 至 7（共 8 个） | `[0, 1, 2, 3, 4, 5, 6, 7]` | 完全一致 |
| 一级访存地址摘要（`vector_add` / `rmsnorm` 存储端） | 连续完整 / 提及边界 | `contiguous`（步长 4 B，跨度 1024 B）/ `not captured` | 体现静态指针证明边界 |

### 课堂常见十三问解答

1. **什么是核函数（kernel）**。核函数是在加速卡上并行执行的小型计算程序，神经网络一次前向传播往往会启动数百个核函数；本实验中的 `vector_add` 与 `rmsnorm` 就是用 Triton 语言手写的两个核函数。
2. **为什么性能查看器表格里总有一半是 `nan`**。因为同一个 `.hatchet` 文件合并了两棵互不挂载对方指标的子树，脚本手写的语义标签（`elementwise`、`normalization`）只携带脚本注入的 `bytes`、`flops32` 与 `cpu_time`，而底层按核函数名构建的子树只携带发射耗时与指令访存字节，查询任一侧指标都会使另一侧留空。
3. **为什么运行 `-m time/ns` 会直接报错**。当前国产卡路径没有名为 `time` 的通用指标，查询前必须先执行 `--list` 查看该文件实际包含的指标名。
4. **为什么单次核函数发射只需 0.38 毫秒，ixKN 报告却显示 123.5 毫秒**。`ixKN` 为了搜集性能事件会将每个核函数重放数十次，报告数字是全部重放轮次的累加耗时，切勿将其当作单次核函数执行耗时。
5. **为什么运行总长约 80 秒的脚本会报告 47 秒的 `cpu_time`**。该字段记录的是被包裹重放代码区段的整体挂钟时间，包含了设备重放等待时间。
6. **为什么看不到显存带宽利用率、流多处理器占用率或算术指令条数**。这类细粒度硬件计数器依赖特定芯片厂商的私有性能监控单元，当前 BI-V150 路径暂未导出这些计数器，可稳定获取的是主机发射耗时、指令级读写字节数与脚本注入指标。
7. **为什么 Profiler 必须用命令行包裹启动，而 Debugger 直接用 Python 就能跑**。`ixKN` 属于外部进程级探针，必须在目标进程启动瞬间完成挂载；Debugger 则在 Triton 编译核函数时直接把采集指令织入核函数二进制码中，普通 Python 进程启动即可生效。
8. **重放日志里的 `HOST MEMORY` 警告意味着什么**。当程序涉及主机侧锁页内存时，核函数重放模式无法可靠读取加速卡内部的硬件计时器，这也解释了为何最终文件中只保留了主机侧发射耗时。
9. **`.hatchet` 文件是什么格式**。它是基于 JSON 的调用树加指标字典格式，由 `llnl-hatchet` 库解析，`flagtree-profiler-viewer` 则是其命令行展示前端。
10. **调试器的一级（Level 1）与二级（Level 2）该如何配合选择**。一级仅保存每条语句的聚合统计量，开销极低，负责把问题锁定到“哪一条语句”；二级把每个通道的全部数值与地址落盘为海量 `.npy` 文件，仅在一级锁定可疑语句后开启，用于进一步查明“哪几个通道”。
11. **`element_count` 与 `active_lane_count` 有何区别**。`element_count` 是语句中逻辑张量块的宽度（例如 256），而 `active_lane_count` 是在掩码（`mask`）生效后真正访问了内存的活跃通道数。
12. **为什么 `vector_add` 有完整地址摘要，而 `rmsnorm` 显示 `not captured`**。天数智芯后端仅对编译期能够静态证明连续性的简单指针表达式生成地址摘要，`rmsnorm` 的二维行偏移表达式 `x_ptr + row * n_cols + cols` 超出当前可证模式，工具选择如实留空而不做不可靠猜测。
13. **Debugger 会自动给出“此处发生除零错误”的文字诊断吗**。不会，当前版本负责忠实提供逐语句的 `zero_count`、`inf_count` 与 `nan_count` 演化证据，由开发者顺着因果链判读具体数学根因。

### 上游指南与真机实测关键差异核对表

为避免读者或助教对照上游仓库原始英文/中文 README 操作时因细节出入产生困惑，下表归纳了真机实测核实的重点差异及应对方式。

| 阶段步骤 | 上游原始说明 | BI-V150 真机实测表现 | 推荐实操处理方式 |
| --- | --- | --- | --- |
| 环境与代码 | 默认实验机已放好实验目录 | 初始 `/root` 为空，无预置课程脚本 | 自行从 `flagos-ai/OpenCourse` 拷入 `/root/flagprism-lab/` |
| P-1 卸载 | 反复执行 `pip uninstall triton` 直至清空 | 基础镜像未预装任何社区版 `triton` | 执行一次即可，看到跳过提示属正常现象 |
| P-2 查看器 | 用 `flagtree-profiler-viewer` 查看基础用法产物 | 抛出 `IndexError`，因直跑生成的 `.hatchet` 为空树 | P-2 仅看终端输出理解接口，不调用查看器 |
| P-2 包裹重跑 | 提示可用 `flagtree-profiler --ixkn` 包裹基础脚本 | 报多会话冲突错误，删减会话或 `finalize` 仍不兼容 | 记录为当前 CLI 与内嵌会话接口互斥限制，直接进 P-3 |
| P-3 退出码 | 未提及进程退出状态码 | `flagtree-profiler --ixkn` 成功跑完仍返回退出码 `245` | 严禁以 `$?` 判成败，以 `.hatchet` 落盘为准 |
| P-3 导出后缀 | `--ixkn-export-profile prof_tianshu.ixkn` 存为同名文件 | 实际落盘文件名为 `prof_tianshu.ixkn.ixkn-rep` | 按 `.ixkn-rep` 后缀查找底层重放文件 |
| P-4 依赖安装 | 安装 `llnl-hatchet` 即可查看 | 自动将 `pandas` 由 3.0.5 降至 2.3.3 并报 `torchdebug` 警告 | 警告不影响本实验任何步骤，告知学生无需回滚 |
| P-5 / P-6 双树 | 称改用普通 Python 直跑可让耗时挂到语义标签上 | 直跑与 ixKN 一样保持两棵子树分离，耗时从不落入语义标签 | 向学生讲明双子树分离机制，用直跑文件读单次发射耗时 |
| P-6 指令分解 | 称可查看核内每条指令的分解表现 | 子指令节点仅包含读写字节数与次数，耗时列恒为 `nan` | 明确表述为“指令级访存字节分解” |
| P-7 / D-9 图表 | 运行绘图脚本展示实验对比图 | 脚本使用硬编码历史数值且自动回退为英文标签 | 说明图表展示的是工具能力边界参考值而非实时读取本次文件 |
| D-4 / D-6 字段名 | 示例统一写作单数 `full_value_file` | 单实例核函数为单数，多实例核函数为复数 `full_value_files` | 检索报告时统一匹配前缀 `full_value` 或直接查 `tensor_index.json` |
| D-7 汇总脚本 | 不传参默认读取主实验最新报告且直接显示源码语句 | 默认取所有调试目录中最新文件（D-6 后会误取二级报告），且列名为 JSON 路径 | 始终显式传入目标 `.json` 文件路径，并对照 `.txt` 报告映射源码行 |
