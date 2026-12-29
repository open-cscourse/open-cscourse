# 模拟器与仿真

一款尚未流片的新型指令集架构（instruction set architecture，简称 ISA，即软硬件之间约定的指令编码、寄存器集合与访存语义契约）处理器，或者一套规划中的万卡人工智能加速集群互连网络，在晶圆制造回片或机房布线完工之前，无法在物理真机上引导操作系统内核与运行基准负载。现代先进工艺芯片从微架构立项、寄存器传输级（register-transfer level，简称 RTL，即精确到时钟节拍内各触发器与组合逻辑线网信号传输的硬件描述层级）编写到晶圆流片点亮，通常耗时十八至二十四个月、单次流片成本高达数百万至数千万美元；倘若编译器、操作系统内核与深度学习算子库只能等物理样片回片后才启动联调，整代计算平台的交付周期就会拉长一倍以上。工程师用软件在既有主机上构造待研硬件的数字模型，使全栈系统软件得以提前数月在虚拟硬件上运行，却立刻迎面撞上一道悬殊的性能落差：专注于指令架构语义等价的高速执行引擎每秒可推进十亿条以上目标指令，而逐拍求解逻辑门翻转的精细硬件仿真每秒仅能推进数百至数千个时钟周期，不同仿真精度在运行速度上横跨整整六个数量级。

理解这道六个数量级的速度落差，需要区分软件模拟体系中的三组基本边界。实际运行仿真软件的物理中央处理器（central processing unit，简称 CPU）机器称为宿主机（host），被软件数据结构刻画的待模拟处理器或片上系统称为目标机（target 或 guest）。目标机向汇编程序员公开的程序计数器（program counter，简称 PC，用于指示下一条待取机器指令内存地址的专用寄存器）、通用寄存器堆与字节寻址主存统称为架构状态（architectural state）；硬件内部对指令集透明的分支预测历史表、乱序重排序缓冲、各级缓存标签阵列及总线仲裁队列统称为微结构状态（microarchitectural state）。只求严格复现目标指令集输入输出与架构状态转移的系统属于功能模拟（functional simulation 或 emulation），进一步刻画流水线停顿、缓存未命中与互连排队所耗时钟周期数的系统则属于时序仿真（timing simulation）。围绕“以尽可能少的宿主机指令开销换取当前阶段所需的精确状态可观测性”这一主线，现代模拟与仿真技术演化出了分层协同的工程体系。

## 跨六个数量级的速度精度谱系与研发左移

即便手头已经具备同架构物理开发板，工业级芯片与系统软件研发依然高度依赖软件模拟器与时序仿真器，根源在于物理硅片存在三项难以靠硬件自身克服的工程局限。

第一项局限来自软硬件串行等待的时间与资金代价。芯片一旦交付晶圆厂流片，硬件逻辑便固化在光刻层中，无法像软件那样随时重新编译修补。行业内将依靠软件虚拟原型把编译器、操作系统与应用开发提前至流片前并行推进的策略称为研发左移（shift-left）。当架构师计划在 RISC-V 处理器中新增低精度矩阵乘指令时，只需先在功能模拟器中用数百行代码补齐新指令的译码与数值语义，编译器与推理引擎团队便可在数周内跑通算子代码生成与端到端回归；若联调中发现操作数位域限制了寄存器重命名效率，还能在冻结 RTL 代码前及时修订编码，待样片回片上电数小时内即可引导完整软件栈。

第二项局限来自物理硅片的黑盒封闭性与探针侵入效应。真实芯片以 3 GHz 主频翻转数十亿晶体管，外部仪器仅能触及极少数封装引脚；内置的硬件性能监控单元（performance monitoring unit，简称 PMU，即统计指令退休与缓存缺失次数的硬件事件计数器组）虽能汇总宏观缺失率，却无法展示某次跨核原子读写在片上互连内部遭遇了哪一笔后台传输的阻塞。更棘手的是，若在裸机多线程代码中插入串口打印排查死锁，单次打印耗费的数千周期会彻底改变各核线程与外部中断的相对时序，使原本高频复现的竞态故障瞬间隐匿，形成“海森堡缺陷”（Heisenbug）。软件仿真器则将目标虚拟时钟与宿主机物理时间完全解耦：无论宿主机后台花费多少毫秒导出流水线队列快照与互连事务日志，目标虚拟时钟连半拍都不会多走，从而实现零时序侵入的全状态白盒观测。

第三项局限来自异步并发系统的非确定性抖动。真实服务器受晶振温漂、内存周期刷新与网络到达抖动影响，连续两次运行多线程内核极难重现一致的指令交错次序。单线程或确定性同步的软件模拟器在固定随机种子与外部输入序列后，哪怕目标内核在执行十亿条指令后的某一虚拟拍触发嵌套页故障，每次重跑都必定在同一虚拟拍分毫不差地重现现场。这种确定性重放（deterministic replay）能力配合内置远程调试协议桩，使工程师能从容回溯深层内核崩溃链路；同时，功能合规的参考模拟器还充当着硬件验证中的黄金参考模型（golden reference model），在锁步差分测试中逐指令检验 RTL 设计是否偏离架构规范。

![功能模拟、动态二进制翻译、离散事件仿真、微架构模拟与寄存器传输级仿真的速度精度谱系。](fig/sim_spectrum.svg){width=90%}

软件模型在每条目标指令背后刻画的微结构细节越详尽，宿主机推进一个目标周期付出的指令膨胀倍数就越高。如上图所示，用每秒百万条目标指令（million instructions per second，简称 MIPS）或等效时钟频率衡量，主流模拟与仿真技术横跨六个数量级，各层级建模粒度与工程定位对比如下表所示。

| 模拟或仿真层级 | 建模状态范围与时序精度 | 典型运行吞吐量级 | 相对本机减速比 | 代表工具与核心工程场景 |
|---|---|---|---|---|
| 动态二进制翻译功能模拟 | 仅维护架构状态，无周期时序概念 | 100 至 1000 MIPS | 约 3 至 30 倍 | QEMU（跨架构应用运行、数秒内快速引导完整操作系统） |
| 解释型指令集参考模拟 | 逐指令精确架构状态与特权异常规范 | 5 至 50 MIPS | 约 60 至 600 倍 | Spike、RARS（汇编教学、新指令集原型、硬件差分黄金预言） |
| 离散事件驱动全平台仿真 | 核心、计算簇、搬运引擎与互连近似时序 | 5 至 50 MIPS | 约 60 至 600 倍 | GVSoC（异构多核与端侧智能片上系统算子调优及架构探索） |
| 执行驱动详细微架构模拟 | 乱序流水线、分支预测与多级缓存逐拍状态 | 0.05 至 0.5 MIPS | 约 10,000 至 100,000 倍 | gem5 O3CPU（新型处理器微架构机制定量评估与学术研究） |
| 寄存器传输级软件仿真 | 硬件描述语言综合前逐拍触发器与线网翻转 | 0.1 至 10 kHz 等效主频 | 约 300,000 至 10,000,000 倍 | Verilator、VCS（芯片流片前精确逻辑功能验证与波形排障） |
| 现场可编程门阵列原型 | 映射至可重构硬件查找表上的真实综合电路 | 5 至 100 MHz 等效主频 | 约 30 至 600 倍 | FPGA 原型验证板（流片前全系统长稳压力测试与高速驱动联调） |

审视这笔时间账本即可看清分层协同的必要性。一段在 3 GHz 真机上 1 秒跑完的三十亿条指令，在动态二进制翻译（dynamic binary translation，简称 DBT，即运行期将目标机器码按块即时编译为宿主机原生机器码的技术）模拟器 QEMU 上只需 5 至 15 秒；放到 gem5 乱序周期级微架构模拟器上需运行近百小时；送入 RTL 软件仿真器则需数月。工程团队因此先用 QEMU 秒级完成内核引导与负载快进，用 GVSoC 开展异构片上系统算子迭代，用统计采样加速后的 gem5 评估微架构瓶颈，最后将高风险边界序列送入 Verilator 或现场可编程门阵列（field-programmable gate array，简称 FPGA，即由海量可编程查找表与互连开关构成、可重配置为特定数字电路的半定制芯片）完成流片签核。

## 指令集功能模拟器的状态建模与解释循环

从零构建模拟系统时，最易保证语义零歧义的基准形态是一台逐条推进的指令集功能解释器。高校计算机组成课程广泛采用的图形化教学模拟器 RARS、网页端轻量模拟器 Venus，以及官方黄金参考模拟器 Spike，核心均遵循同一构造：用宿主机数据结构精确表达目标架构状态，并在主循环中周而复始地执行取指、位域译码与状态写回。教学模拟器之所以能同屏呈现汇编源行、伪指令展开、十六进制机器码以及刚被改写的寄存器高亮，甚至支持真实硅片难以企及的单步回退（undo step），本质上正是在解释器每次状态写回前将增量修改记录压入宿主机撤销栈，使初学者能够反复倒带观察函数调用期间栈指针 `sp` 的进退与返回地址 `ra` 的保存恢复。

架构状态建模的第一步是封装寄存器与硬件不变量。以 32 位 RISC-V 基础整数加压缩扩展（RV32IC）为例，核心包含 32 位无符号整数 `pc` 与长度为 32 的数组 `regs[0..31]`。架构规范要求零号寄存器 `x0` 硬连线为常数 0，任何以 `x0` 为目的寄存器的指令（如 `addi x0, x0, 123`）均合法退休且不得改变其零值。解释器只需在每条指令写回末尾无条件置 `self.regs[0] = 0`，便能以极低复杂度捍卫该不变量。

第二步是化解大寻址空间与宿主机内存开销的冲突。32 位与 64 位目标机分别拥有 4 GiB 与 $2^{64}$ 字节寻址范围，而测试代码与运行栈实际触碰的内存常不足几十千字节；启动即申请连续大数组会瞬间耗尽宿主机内存。通用解法是构造按 4 KiB（$2^{12} = 4096$ 字节）按需分配的稀疏分页内存字典：以页号 `addr >> 12` 为字典键、低 12 位为页内偏移，读空白页直接返回零，首次写入某页时才动态分配 4096 字节缓冲区。再于读写入口挂载外设物理区间表，将落在特定高地址窗口（如串口基址 `0x10000000`）内的请求转发给外设状态机回调，即可统一承接主存访问与内存映射输入输出（memory-mapped input/output，简称 MMIO，即将外设寄存器编入统一物理地址空间、借普通访存指令操控设备的机制），如下所示。

```python
    def load_u32(self, addr):
        """读取 32 位小端序字，若命中外设地址区间则转发至 MMIO 读回调。"""
        handler, rel = self._find_mmio(addr)
        if handler is not None:
            return handler("R", rel, 0) & 0xFFFFFFFF
        lo = self.read_u16(addr)
        hi = self.read_u16(addr + 2)
        return (lo | (hi << 16)) & 0xFFFFFFFF

    def store_u32(self, addr, val32):
        """写入 32 位小端序字，命中外设区间走 MMIO 回调，普通内存按需建页。"""
        handler, rel = self._find_mmio(addr)
        if handler is not None:
            handler("W", rel, val32 & 0xFFFFFFFF)
            return
        self.store_u16(addr, val32 & 0xFFFF)
        self.store_u16(addr + 2, (val32 >> 16) & 0xFFFF)
```

状态容器就绪后，解释器依托取指、译码与执行主循环推进目标程序，其数据流与运行期瓶颈如下图所示。

![指令集解释器的架构状态容器、混合位宽取指译码执行主循环与性能瓶颈示意图。](fig/isa_interpreter.svg){width=88%}

在取指与位域译码阶段，RISC-V 压缩指令扩展允许 2 字节短指令（如 `c.addi x1, 4`）与 4 字节标准指令按 2 字节边界混排。解释器先读取 `pc` 处低 16 位半字并检查最低两位是否为 `0b11`：不等则判定为 16 位压缩指令，译码执行后步进 2 字节；恰为 `0b11` 则续读 `pc + 2` 处高 16 位拼成 32 位标准指令，顺序执行后步进 4 字节。提取立即数时必须实施严谨的二进制补码符号扩展（sign extension）：例如条件分支指令 `bne` 的 13 位有符号偏移量被打散排布在第 31、7、30 至 25 及 11 至 8 位，移位拼合后须按最高符号位补齐高位，才能将向后回跳偏移正确还原为负数，并以当前分支指令 `pc` 为基准完成相对跳转。

当指令流遇到环境调用指令 `ecall` 时，功能模拟器来到用户态应用模拟与全系统硬件虚拟化模拟的分水岭，两条承接路径的架构差异如下图所示。

![用户态系统调用转发模拟与全系统虚拟内存管理、外设及中断控制器模拟的架构对比。](fig/syscall_vs_fullsys.svg){width=88%}

对照上图左栏，在用户态模拟模式（如在 x86-64 主机上运行 `qemu-riscv64 ./app` 或在 RARS 中执行汇编程序）下，模拟器未装载目标机内核；捕获 `ecall` 后直接读取 `a7`（`x17`）系统调用号与 `a0` 至 `a2`（`x10` 至 `x12`）参数，转换为宿主机等价的控制台输出、文件读写或退出调用，由宿主机内核代办并写回 `a0`。对照上图右栏，在全系统模拟模式（如 Spike 默认模式或 `qemu-system-riscv64`）下，模拟器忠实扮演裸机硬件：遇到 `ecall` 时按特权规范将当前 `pc` 存入异常程序计数器 `mepc`，记录异常原因 `mcause`，将特权级抬升至机器态（或监管态），再把 `pc` 跳往异常向量基址 `mtvec` 指向的目标机内核陷入入口，交由内部操作系统接管。以下 `MiniRV32Sim` 代码对比了双模 `ecall` 分流逻辑。

```python
class MiniRV32Sim:
    """极简 RV32I/C 指令集功能模拟器，支持用户态系统调用代理与全系统异常陷入两种模式。"""

    def __init__(self, mem=None, full_system=False, mtvec=0x8000):
        self.pc = 0
        self.regs = [0] * 32
        self.mem = mem if mem is not None else SparsePageMemory()
        self.full_system = full_system
        self.mtvec = mtvec
        self.mepc = 0
        self.priv = "U"
        self.halted = False
        self.out_stream = []
        self.inst_count = 0
        self.decode_count = 0

    def handle_ecall(self, inst_len):
        """处理 ecall 指令，用户态模式直接代理服务，全系统模式陷入 mtvec 特权入口。"""
        if self.full_system:
            self.mepc = self.pc
            self.priv = "M"
            self.pc = self.mtvec
            return
        sysno, arg0 = self.regs[17], self.regs[10]  # a7=x17, a0=x10
        if sysno == 1:
            self.out_stream.append(sign_extend(arg0, 32))
        elif sysno == 93:
            self.halted = True
        self.pc += inst_len
```

将一段混合了 `addi x0, x0, 123`、32 位 `lw`、`add`、`bne` 与 16 位压缩指令 `c.addi x1, 4` 的 40 元素数组求和程序装入该解释器：用户态模式下，4 GiB 地址空间按需仅分配了 1 个 4 KiB 内存页，`x0` 全程保持为零，累计单步解释退休 169 条动态指令后输出总和 820；切至全系统模式并向 `0x10000000` 写入编码 65（字符“A”）再执行 `0x0C` 处的 `ecall` 时，存储操作当场触发虚拟串口发送回调，`ecall` 则将 `mepc` 置为 `0x0C`、特权级切至机器态并令 `pc` 准确跳往内核入口 `0x8000`。

## 全系统硬件虚拟化与动态二进制翻译提速

要让未经修改的现代操作系统内核（如 Linux 内核）在全系统模拟器上完成引导与多进程抢占调度，软件还须在底层补齐三大系统级硬件组件。第一是虚拟内存管理单元（memory management unit，简称 MMU，负责按页表将虚拟地址实时译为物理地址并校验访问权限的硬件部件）。开启分页后目标机每次取指与访存均给出目标虚拟地址；若每次都在软件里按页表基址寄存器（如 RISC-V `satp`）逐级读取多级页表，单次加载就会膨胀成上百条宿主机指令。法布里斯·贝拉（Fabrice Bellard）开创的 QEMU 为此引入直接映射结构的软件旁路转换缓冲（software translation lookaside buffer，简称软快表，即缓存目标虚拟页号至宿主机内存指针映射的高速查找表）[^126-bellard-2005]，命中时仅凭三四条宿主比较与指针加法指令即可完成访存，仅在未命中或跨页时回退至页表游走慢路径。第二是串口、块设备与网卡等外设 MMIO 状态机。第三是虚拟中断控制器（如 RISC-V CLINT 与 PLIC）与虚拟定时器，按时置位挂起中断并在指令边界异步打断虚拟核，驱动目标内核时间片调度。

[^126-bellard-2005]: 见 Fabrice Bellard 于 2005 年在 USENIX 年度技术会议（USENIX ATC）发表的论文《QEMU, a Fast and Portable Dynamic Translator》，奠定了微操作动态二进制翻译、块链接与软快表全系统模拟基石。

补齐硬件语义后，逐条解释器的性能瓶颈便凸显出来。上述仅含 13 条静态指令的数组求和程序在运行期退休了 169 条动态指令，逐条解释器也随之重复执行了 169 次内存取指与位域掩码拆解。真实负载超过九成时间停留在少数热点循环基本块内；解释器不仅每轮迭代重复拆解同一机器码，而且所有指令在译码末尾都汇聚到同一跳表出口做间接跳转，剧烈变化的目标地址极易令宿主机超标量处理器的间接分支预测器频繁失误并冲刷流水线。

突破这一瓶颈的核心手段是动态二进制翻译，其面向机器指令流的即时编译（just-in-time compilation，简称 JIT，即运行期将高频代码片段动态编译为本机原生指令并缓存复用的技术）与块链接机制如下图所示。

![动态二进制翻译将目标基本块经微操作中间表示编译入代码缓存并借块链接与写保护钩子兼顾高速与一致性。](fig/dbt_chaining.svg){width=90%}

如上图所示，翻译引擎首次遇到尚未缓存的目标 `pc` 时，从该单入口连续向后扫描指令流直至首条分支、跳转或系统调用，将这段序列切为一个翻译基本块（translation block，简称 TB）。在 QEMU 的微代码生成器（Tiny Code Generator，简称 TCG）中，前端先把基本块内所有目标指令提升为架构无关的微操作中间表示（intermediate representation，简称 IR，即介于目标与宿主指令集之间的平台无关抽象指令序列），使 $M$ 种目标架构与 $N$ 种宿主架构仅需 $M + N$ 个前后端模块即可互通；经局部常量折叠与寄存器分配后，后端将其批量编译为宿主机原生机器码存入翻译代码缓存（code cache）。

为免每跑完一个原生块都退回顶层调度循环查哈希字典寻找下一块，引擎在原生块末尾预留跳转槽位实施块链接（block chaining）：一旦后继目标块也已驻留缓存，便将前驱块末尾原地修补为直接跳往后继缓存块入口的宿主原生跳转指令，使热点循环在代码缓存内连续运转，仅在块首轻量轮询虚拟中断标志。同时，为兼容自修改代码或目标机内部即时编译器改写代码段，引擎维护“目标物理页号到翻译块集合”的反向索引并挂载页写保护钩子；侦测到代码页写入即按页清空陈旧翻译块并切断入边链接，如下面 `BlockCacheEngine` 的建块逻辑所示。

```python
    def translate_block(self, start_pc):
        """从单入口扫描至分支或系统调用，一次性译码构建基本块并填入代码缓存。"""
        cur_pc = start_pc
        body_ops = []
        while True:
            dec = decode_one(self.sim.mem, cur_pc)
            self.sim.decode_count += 1
            tag, length = dec[0], dec[1]
            self.page_to_pcs.setdefault(cur_pc >> PAGE_SHIFT, set()).add(start_pc)
            cur_pc += length
            if tag in ("BNE", "ECALL"):
                tb = TranslationBlock(start_pc, cur_pc, body_ops, dec)
                self.code_cache[start_pc] = tb
                return tb
            body_ops.append(dec)
```

在同一段 169 条动态指令的数组求和负载上，基本块缓存与块链接将静态位域译码次数从 169 次压降至冷启动建块时的 17 次，顶层缓存字典查找仅发生 4 次，38 次循环迭代回边全部顺着块链接指针直接跳转；当运行期向已缓存代码页首地址 `0x00` 覆写装载立即数 42 的新指令字时，写钩子当场清空第 0 页陈旧块并解除链接，重跳回 `0x00` 时无缝重译得出新结果 42。

## 离散事件全平台仿真与百亿指令统计采样

动态二进制翻译舍弃了微结构延迟，无法回答“给片上共享存储扩充一倍存储体能消除多少算子停顿拍”这类架构设计问题。按照功能与时序是否存在反向闭环耦合，体系结构时序仿真分为踪迹驱动仿真（trace-driven simulation）与执行驱动仿真（execution-driven simulation），对比如下图所示。

![离线录制单向回放的踪迹驱动模拟与功能微架构在线闭环耦合的执行驱动模拟对比。](fig/trace_vs_exec.svg){width=90%}

如上图上半部所示，踪迹驱动仿真先用功能模拟器离线录下退休指令与访存地址文件，再单向送入缓存或分支评估器回放；它轻量易并行，却丢失了乱序处理器在分支错误投机路径上发出的预取对缓存行的污染，也固化了多核线程获取原子锁的先后次序。上图下半部以 gem5 为代表的执行驱动仿真则令功能执行与乱序流水线、缓存一致性协议在线闭环联动[^126-binkert-2011]（提供快进用 `AtomicSimple`、访存时序耦合 `TimingSimple` 与逐拍乱序流水 `O3CPU`），真实保留错路径访存与锁争用反馈，代价是全周期 `O3CPU` 吞吐回落至每秒十余万条指令。

[^126-binkert-2011]: 见 Nathan Binkert 等人于 2011 年在《ACM SIGARCH Computer Architecture News》发表的论文《The gem5 Simulator》，整合了多指令集执行驱动微架构与缓存一致性仿真框架。

在端侧人工智能加速器与异构多核片上系统（system-on-chip，简称 SoC，即单芯片集成主控核、多核计算阵列、搬运引擎与片上存储的系统芯片）设计中，瓶颈常源于主控核、并行计算簇、异步直接内存访问（direct memory access，简称 DMA，即无需核心逐字干预、在后台独立完成大块数据搬运的硬件引擎）以及共享紧耦合数据存储器（tightly-coupled data memory，简称 TCDM）的并发争用。苏黎世联邦理工学院与博洛尼亚大学开源 PULP 生态推出的全平台仿真器 GVSoC 采用离散事件驱动仿真（discrete-event simulation，简称 DES，即仅在组件状态跃迁的离散未来时刻推进虚拟时钟并触发回调的机制）兼顾了高吞吐与时序精度[^126-haugou-gvsoc]，如下图所示。

[^126-haugou-gvsoc]: 见 Germain Haugou、Francesco Conti、Luca Benini 等人在开源 RISC-V PULP 平台发布的异构片上系统仿真器 GVSoC 技术文献，达成数十 MIPS 吞吐与低于百分之十周期误差的协同评估。

![离散事件仿真器以最小堆优先队列推进虚拟时间戳，零开销跨过空闲拍并捕捉计算搬运重叠与总线排队。](fig/gvsoc_des.svg){width=90%}

不同于逐拍轮询所有空闲组件的周期驱动循环，离散事件引擎维护一个按时间戳 $t$ 升序排列的最小堆优先队列。当 $t = 0$ 时计算簇启动耗时 28 拍的张量分块乘加，同时 DMA 启动耗时 32 拍（128 字节除以每拍 4 字节带宽）的数据块预取并将总线占用截止时刻记为 `bus_free_at = 32`，两者仅各自向最小堆压入一条未来完成事件；当 $t = 10$ 时主控核发起一笔需占线 6 拍的 24 字节控制读取，总线仲裁模型比对当前时刻 10 与 `bus_free_at = 32`，直接算出该请求需排队停顿 22 拍并在 $t = 38$ 完成。如下面的 `EventDrivenSoCSim` 代码所示，整个 38 拍三方并发流程仅弹出 4 个离散事件便精确结算完毕，支撑算子工程师敏捷调优双缓冲异步 DMA 流水线。

```python
    def run_until_idle(self):
        """按时间戳单调弹出事件并直接跳至事件时刻，零开销跳过中间空闲周期。"""
        while self._queue:
            ts, _, callback = heapq.heappop(self._queue)
            self.now = ts
            self.events_processed += 1
            callback()
        return self.now

    def request_bus_transfer(self, tag, bytes_len, bw_bytes_per_cyc, on_done):
        """模拟共享片上互连总线仲裁与带宽耗时，若总线繁忙则自动顺延排队。"""
        xfer_cycles = math.ceil(bytes_len / bw_bytes_per_cyc)
        start_at = max(self.now, self.bus_free_at)
        stall = start_at - self.now
        finish_at = start_at + xfer_cycles
        self.bus_free_at = finish_at
```

当架构师必须动用慢速 `O3CPU` 评估包含数百亿条动态指令的标准基准负载（如 SPEC CPU 或大模型推理层）时，蒂莫西·舍伍德（Timothy Sherwood）等人提出的 SimPoint 统计采样方法利用了大型程序的阶段性行为（phase behavior）[^126-sherwood-2002]：程序在固定指令切片内的每指令周期数（cycles per instruction，简称 CPI，即退休单条指令平均消耗的时钟周期数）与该切片执行静态基本块的频次比例高度绑定，采样流程如下图所示。

[^126-sherwood-2002]: 见 Timothy Sherwood、Erez Perelman、Greg Hamerly 与 Brad Calder 于 2002 年在 ASPLOS 顶会发表的论文《Automatically Characterizing Large Scale Program Behavior》，确立了基本块向量聚类采样仿真方法。

![基于基本块向量聚类挑选代表切片并经架构检查点恢复与微结构预热窗口还原全程序性能的采样流程。](fig/simpoint_sampling.svg){width=90%}

工程师先用高速功能模拟器跑完负载，按固定窗口提取归一化基本块向量（basic block vector，简称 BBV）并按曼哈顿距离聚类，从每个簇选出一个代表切片（记下簇权重 $w_k$）转存其入口处的架构检查点（checkpoint）。由于架构检查点不含高速缓存标签与分支预测历史，刚载入详细周期模型时缓存处于全空冷态；若直接开始记账，原本驻留缓存的热点数据会遭遇强制冷启动缺失而推高采样 CPI。因此必须在测量窗口前垫入一段微结构预热窗口（warm-up window）将缓存与分支表填热，再采集实测 $\text{CPI}_k$ 按 $\widehat{\text{CPI}} = \sum_k w_k \cdot \text{CPI}_k$ 还原全局耗时，如下列 `measure_window_cpi` 所示。

```python
def measure_window_cpi(addrs, num_sets=16, warmup=0, measure=32, base_cyc=1, miss_pen=20):
    """从冷缓存状态出发先执行 warmup 步预热，再统计 measure 步测量窗口内的实测 CPI。"""
    cache_tags = [-1] * num_sets
    cycles = 0
    measured = 0
    for idx, addr in enumerate(addrs[: warmup + measure]):
        line = addr >> 6
        s_idx, tag = line % num_sets, line // num_sets
        hit = cache_tags[s_idx] == tag
        cache_tags[s_idx] = tag
        step_cyc = base_cyc if hit else (base_cyc + miss_pen)
        if idx >= warmup:
            cycles += step_cyc
            measured += 1
    return cycles / max(1, measured)
```

在一段全长 640 步的两阶段访存流（七成五为 4 缓存行复用热点、二成五为流式扫描，全量真实 CPI 为 6.125）中，无预热（`warmup = 0`）直接采样得出的估算 CPI 高达 9.750，相对偏差达 59.2%；垫入 16 步预热填热缓存后，仅实际测量全程序百分之五的步数便使估算值收敛至 6.000，相对误差骤降至 2.0%。工业界在评估百亿指令服务器负载时，还将动态二进制翻译、硬件虚拟化快进与检查点采样串联成多级混合流水线：先以每秒数亿条指令的功能引擎快速推进到各个聚类代表窗口前数百万条指令处落盘检查点，再并发启动数十个容器进程，并行加载各代表点检查点完成缓存与分支预测表预热及详细乱序周期窗口测量，把原本需要串行仿真数周的架构方案选型压缩至半小时以内。开展仿真实验时还须严防三类评估陷阱：一是孤立对比 CPI 或动态指令数，忽视真实执行时间由动态指令数、CPI 与时钟周期三者乘积共同决定；二是只截取程序开头数千万条动态链接与初始化指令做周期仿真，将启动期误作核心算子稳态；三是在多线程全系统仿真中将自旋锁（spin-lock）高频空转退休的无效指令计入吞吐，导致锁争用越剧烈表面指令吞吐反而越高的假象，此时必须以完成固定有效工作量的端到端虚拟耗时作为唯一标尺。

至此，从版本控制、构建系统、性能剖析、调试追踪、自动化测试直到跨越六个速度数量级的模拟与仿真体系，计算机系统工程工具链已全部齐备。接下来进入第二章数据表示与指令集基础后，这套亲手拆解过的取指译码解释器将成为透视二进制补码运算、浮点边界与机器级程序执行的直接实验台。

## 参考来源

| 来源文献或手册 | 作者或机构 | 年份与出处 | 对应本节核心机制 |
|---|---|---|---|
| 《QEMU, a Fast and Portable Dynamic Translator》 | Fabrice Bellard | 2005 年发表于 USENIX 年度技术会议（USENIX ATC） | 动态二进制翻译、TCG 微操作中间表示、块链接与软快表全系统模拟 |
| 《The gem5 Simulator》 | Nathan Binkert 等 | 2011 年发表于《ACM SIGARCH Computer Architecture News》第 39 卷第 2 期 | 执行驱动多精度处理器微架构与多级缓存一致性仿真框架 |
| 《Automatically Characterizing Large Scale Program Behavior》 | Timothy Sherwood, Erez Perelman, Greg Hamerly, Brad Calder | 2002 年发表于国际体系结构顶会 ASPLOS | 大型程序阶段性行为、基本块向量（BBV）聚类与 SimPoint 统计采样仿真 |
| GVSoC 开源异构片上系统仿真器技术文献与文档 | Germain Haugou, Francesco Conti, Luca Benini 等（ETH Zurich & Università di Bologna） | RISC-V PULP 平台技术发布与 IEEE DATE 相关论文 | 面向多核计算簇与异步 DMA 协同的最小堆离散事件驱动全平台仿真 |
| 《Computer Architecture: A Quantitative Approach》（第 6 版）及 RISC-V 指令集手册与 Spike 源码 | John L. Hennessy, David A. Patterson；Andrew Waterman, Krste Asanović | 2017 年 Morgan Kaufmann 出版；RISC-V International 官方规范与 `riscv-isa-sim` | 体系结构定量评估方法、性能公式陷阱以及 RV32I/C 黄金参考解释器语义 |
