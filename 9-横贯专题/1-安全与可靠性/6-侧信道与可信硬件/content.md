# 侧信道与可信硬件

内存安全、进程沙箱与密码协议通常依托两项隐含抽象。其一是指令集架构（Instruction Set Architecture，简称 ISA，软件与处理器硬件之间约定的指令语义与可见寄存器契约）能够严密遮蔽底层物理与微结构状态，只要内存管理单元（Memory Management Unit，简称 MMU，按页表权限位拦截越权访存的硬件部件）禁止跨进程读取受保护页帧且密码算法具备数学难解性，对手便无从获知机密。其二是本机操作系统内核与云端虚拟机监控器（Hypervisor，又称 VMM，负责调度并隔离多台虚拟机的特权软件）位于可信计算基（Trusted Computing Base，简称 TCB，一旦失效即危及全局安全目标的最小软硬件集合）之内并忠实执行隔离。

在真实硅片与多租户公有云中，这两项假设均面临突破。现代处理器为提高吞吐共享多级缓存、分支预测器与超标量乱序流水线，主存与闪存亦受电荷弛豫与异地写入约束，计算伴随的执行耗时、缓存占用、瞬态功耗与电荷残留会将密钥逐比特泄出边界之外。同时，在公有云与大模型云端推理集群中，宿主机内核、Hypervisor 与机房管理员皆处于租户信任边界之外，迫使处理器硬件自底向上构建芯片信任根、度量启动链、实时内存加密隔离及硅片物理安全原语。

## 算法计时、功耗辐射与共享缓存侧信道

数学密码分析将算法视为黑盒函数，但在真实硅片上，互补金属氧化物半导体（Complementary Metal-Oxide-Semiconductor，简称 CMOS，现代数字芯片的基本晶体管电路工艺）晶体管翻转会消耗纳秒级延迟、汲取瞬态电流并辐射电磁波。侧信道攻击（Side-Channel Attack，绕过正面破解数学难题或权限检查，转而采集计算伴随的耗时、缓存状态、功耗或电磁副产物以逆向推导秘密的攻击方式）正是利用了抽象契约与物理实现之间的缝隙。

近场物理侧信道以智能卡与嵌入式芯片的功耗分析最具代表性。简单功耗分析（Simple Power Analysis，简称 SPA，直接观察单次加密示波器电流波形以区分高耗电操作的攻击）可直接辨识公钥模平方与模乘法的电流轮廓差异。当单次波形被噪声遮蔽时，Paul Kocher 等人于 1999 年提出的差分功耗分析（Differential Power Analysis，简称 DPA，采集大量不同输入下的瞬态功耗轨迹，按猜测子密钥分组求均值差以凸显微弱密钥相关信号的统计攻击）便能发挥威力[^916-1]。攻击者猜测高级加密标准（Advanced Encryption Standard，简称 AES，分组宽度为 16 B 的对称分组密码）首轮字节代换的 1 字节子密钥，按预测中间比特为 0 或 1 将数千条波形分为两组求均值差；错误猜测下噪声随机抵消趋近于零，正确子密钥下充放电差异叠加出显著尖峰，从而逐字节恢复完整密钥。近场电磁探针遵循相同统计机理，且无需物理切断供电线。

与近场物理探针相比，软件计时与缓存侧信道无需物理接触即可同机或跨网实施，危害更为深远。算法级计时侧信道由 Paul Kocher 于 1996 年系统揭示[^916-2]，主要表现为三类形态。第一类是逐字节短路比对：若口令或消息认证码（Message Authentication Code，简称 MAC，用于校验报文完整性的对称认证标签）校验在首个不等字节处提前返回，攻击者逐字节枚举 256 种取值并观测微小耗时抬升，32 B 标签的 $256^{32} = 2^{256}$ 暴力搜索随即退化为 $256 \times 32 = 8192$ 次线性试探。第二类是秘密相关分支：平方乘模幂计算 $m^d \bmod N$ 时，每轮固定执行模平方，仅在私钥比特 $d_i = 1$ 时执行模乘法，总耗时直接暴露私钥汉明重量乃至逐位取值。第三类是秘密下标查表：早期纯软件 AES 借助预计算查找表（T-table，四张各 1 KiB 的 256 项内存表）以明文异或密钥字节查表；因处理器以 64 B 缓存行（Cache Line，缓存与主存间数据搬运的最小单位）调入数据，密钥字节直接映射为可被探测的片上缓存足迹。

软件探测缓存足迹依赖存储层次逾一个数量级的延迟鸿沟。在典型 3.0 GHz 处理器上，一级数据缓存（L1D，紧邻核心的私有高速缓存）命中约需 3 至 4 ns，多核共享的末级缓存（Last-Level Cache，简称 LLC，通常为三级缓存 L3）命中约需 10 至 15 ns，而缓存缺失访问片外动态随机存取存储器（Dynamic Random-Access Memory，简称 DRAM，由电容与晶体管构成的系统主存）往返延迟达 70 至 100 ns（逾 200 周期）。普通用户态程序调用时间戳计数器指令（如 x86 的 `rdtsc`）即可清晰分辨命中与缺失，衍生出两类经典共享缓存侧信道，流程对比如下图所示。

![共享组相联缓存两类经典时序侧信道对比：上半部为无需共享内存页的缓存组冲突探测 Prime+Probe，下半部为依托共享只读页与 clflush 指令的单缓存行探测 Flush+Reload。](fig/cache_side_channel.svg){width=92%}

第一类是预填充与探测攻击（Prime+Probe，在无共享内存条件下借组相联缓存同组路数有限的冲突特性探测受害者访存组号的攻击）[^916-3]。在 $W$ 路组相联缓存中，地址中间若干位构成缓存组索引，决定该块只能落入第 $s$ 组的 $W$ 个槽位之一。攻击者先读取自有缓冲区内均映射到组 $s$ 的 $W$ 个地址填满全部槽位（Prime）；待受害者运行后，若受害者访问同组秘密地址，硬件最近最少使用（Least Recently Used，简称 LRU，优先淘汰最久未访缓存行的替换策略）电路会踢出攻击者一路缓存行；攻击者重读该 $W$ 个地址计时（Probe），观测到约 84 ns 主存缺失尖峰即确认受害者触碰组 $s$。多租户云主机上即使虚拟机彼此隔离，只要共享包容式 LLC 仍可跨虚机窃听。

第二类是刷出与重载攻击（Flush+Reload，依托跨进程共享只读物理页与非特权缓存刷出指令，以 64 B 单缓存行粒度探测受害者访存的攻击）[^916-4]。操作系统将动态库（如 `libc`、`libcrypto`）的只读代码与常量页共享映射至多进程，部分宿主机还启用内核同页合并（Kernel Same-page Merging，简称 KSM，后台合并不同虚拟机内相同只读物理页的内存去重机制）。攻击者先用非特权刷出指令（如 `clflush`）借多核一致性协议将目标行从各级缓存逐出（Flush），短暂等待后重读该地址计时（Reload），若延迟落在约 12 ns 命中区间，便能低噪声断定受害者刚执行或加载了该 64 B 缓存行。

## 乱序推测与瞬态执行攻击

2018 年公开的瞬态执行攻击（Transient Execution Attack，利用处理器在分支预测或异常处理期间预先执行、事后被流水线作废的指令所遗留微结构足迹来窃取越权机密的攻击）将微结构侧信道扩展到了所有软硬件隔离边界，代表漏洞为熔断攻击（Meltdown）[^916-5]与幽灵攻击（Spectre）[^916-6]。

现代超标量处理器在分支条件尚未从慢速主存算出或前序指令尚在等待页表权限核查时，不会停顿干等数百周期，而会依据分支预测器与乱序发射队列积极推测执行，将结果暂存于重命名寄存器与重排序缓冲器（Reorder Buffer，简称 ROB，按程序顺序提交结果并在遇异常或误预测时回滚架构状态的硬件队列）。推测窗口内被执行、最终在 ROB 退休时被作废的指令称为瞬态指令。架构师长期假定 ROB 撤销架构寄存器与写缓冲修改即履行了 ISA 契约，却忽略了瞬态加载已把对应缓存行拉入片上缓存，而流水线冲刷并不回滚缓存状态。瞬态执行四步泄密机理与两类入口对比如下图所示。

![熔断（Meltdown）与幽灵（Spectre）诱发瞬态窗口的两类入口对比，以及 ROB 回滚架构寄存器后仍借 256 项探测数组缓存足迹计时还原秘密字节的四步流水线。](fig/transient_exec_leak.svg){width=92%}

Meltdown 利用乱序加载与页表特权检查之间的硬件竞态。传统内核为加速系统调用，将完整内核虚拟空间映射到每个用户进程页表高地址区并仅以超级用户权限位屏蔽用户态访问。在受影响处理器上，用户态读取内核地址时，若数据已在缓存中，底层微操作会先将秘密字节 `s` 取入重命名寄存器并把权限异常记入 ROB 待退休抛出；在异常真正抛出的数十周期窗口内，依赖 `s` 的后续微指令 `probe[s * 64]` 已乱序发射，把用户态 256 项探测数组的第 `s` 条缓存行载入缓存。攻击者捕获异常或用硬件事务内存抑制中止后，对 256 槽位做 Flush+Reload 扫描即可在用户态转储整机内核内存。

Spectre 在权限检查完全正确的前提下，利用分支预测器的统计惯性迫使受害者在合法权限内越界读密。以边界检查绕过（Spectre 变体一）为例，面对内核或浏览器沙箱中的边界判断 `idx < array_len`，攻击者先反复传入合法小下标把预测器训练为强预测成立，再刷出 `array_len` 所在缓存行使其回主存耗时逾 200 周期，随后传入越界下标 `leak_idx` 指向同地址空间内的私钥字节。流水线在等待期间推测条件成立，越界读密并索引探测数组；ROB 回滚架构返回值后，探测数组对应缓存行依然留在缓存中。Spectre 变体二进一步毒化分支目标缓冲器（Branch Target Buffer，简称 BTB，缓存间接跳转历史目标地址的微结构表），跨上下文诱导受害者推测跳往泄密代码片段。

下面的 `victim_bounds_bypass` 与 `flush_reload_recover` 模拟了“架构返回空值、缓存足迹却还原越界秘密”的完整闭环，并预留了无分支数组下标位掩码防御开关。

```python
def victim_bounds_bypass(
    cache: SetAssociativeCache, mem: bytes, idx: int, array_len: int,
    probe_base: int, mask_index: bool = False,
) -> int | None:
    """模拟分支预测错误下的瞬态越界访存，架构返回值回滚但缓存行状态保留。"""
    if idx < array_len:
        return mem[idx]
    spec_idx = (idx & (array_len - 1)) if mask_index else idx
    secret_byte = mem[spec_idx]
    cache.access(probe_base + secret_byte * 64)
    return None


def flush_reload_recover(
    cache: SetAssociativeCache, mem: bytes, leak_idx: int,
    array_len: int, probe_base: int, mask_index: bool = False,
) -> int | None:
    """通过 clflush 清空 256 项探测数组并重测访存耗时，从瞬态缓存足迹还原秘密字节。"""
    for b in range(256):
        cache.clflush(probe_base + b * 64)
    victim_bounds_bypass(cache, mem, leak_idx, array_len, probe_base, mask_index)
    hits = [b for b in range(256) if cache.access(probe_base + b * 64) < 20]
    return hits[0] if len(hits) == 1 else None
```

定量核算真实芯片上提取 32 B（256 比特）私钥的信噪比与耗时。实战中为规避硬件流式预取器提前拉入相邻行制造假阳性，探测步长常扩至单页 4096 B（总区 $256 \times 4\text{ KiB} = 1\text{ MiB}$）并乱序扫描。设主频 $f = 3.0\text{ GHz}$（单周期约 $0.333\text{ ns}$），LLC 命中 $t_{\text{hit}} = 12\text{ ns}$（36 周期），DRAM 缺失 $t_{\text{miss}} = 84\text{ ns}$（252 周期），净时间分离度达

$$\Delta t = t_{\text{miss}} - t_{\text{hit}} = 84\text{ ns} - 12\text{ ns} = 72\text{ ns}\quad (216\text{ 个时钟周期})$$

判别阈值取 $t_{\text{th}} = 36\text{ ns}$（108 周期）即可留出逾百周期抗抖动裕量。单轮提取单字节时，刷出 256 槽约需 $256 \times 40\text{ ns} = 10.24\text{ }\mu\text{s}$，瞬态触发约 $0.36\text{ }\mu\text{s}$，乱序重载（1 次命中加 255 次缺失）约 $1 \times 12\text{ ns} + 255 \times 84\text{ ns} = 21.43\text{ }\mu\text{s}$，单轮总计 $T_{\text{round}} \approx 32.0\text{ }\mu\text{s}$。即使为滤除中断噪声每字节采样 $R = 5$ 轮多数投票，单字节仍仅需 $160\text{ }\mu\text{s}$（等效吞吐约 $6.25\text{ KB/s}$），盗取完整 32 B 私钥仅耗约 $5.12\text{ ms}$。

## 横跨软件、系统与微结构的时序防御

关闭缓存与乱序推测会让处理器性能倒退逾一个数量级，因此工业界按资产敏感度构筑了横跨密码软件、系统编译与微结构硬件的三层纵深防御，整体架构如下图所示。

![微结构时序侧信道的三层纵深防御架构：顶层软件落实常数时间编程，中层系统与编译器部署页表隔离、下标掩码与跳转隔离，底层微结构提供缓存分区、加密地址映射与安全推测。](fig/defense_layers.svg){width=92%}

第一层是密码软件的常数时间编程（Constant-Time Cryptographic Programming，指在公开输入长度下，指令序列、访存地址序列与各指令周期数均与秘密比特统计独立的编码规范），包含三项准则。首先，严禁秘密相关的控制流分支与短路退出：二选一数值改用补码取负构造全字宽位掩码 `-(cond_bit & 1)` 并以按位逻辑运算恒定步数完成；比对认证标签须如 `hmac.compare_digest` 般遍历全长累积按位或差异；模幂则用蒙哥马利阶梯隐匿私钥汉明重量。无分支选择 `ct_select_u32` 与全长比对 `ct_bytes_eq` 的实现如下所示。

```python
def ct_select_u32(cond_bit: int, a: int, b: int) -> int:
    """在不引入分支跳转的前提下，利用全 1 或全 0 位掩码恒定步数选择 32 位整数。"""
    mask = -(cond_bit & 1) & 0xFFFFFFFF
    return ((a & mask) | (b & (~mask & 0xFFFFFFFF))) & 0xFFFFFFFF


def ct_bytes_eq(x: bytes, y: bytes) -> bool:
    """按恒定指令步数异或累积全部字节差异，消除逐字节短路比对的前缀耗时侧信道。"""
    if len(x) != len(y):
        return False
    diff = 0
    for bx, by in zip(x, y):
        diff |= bx ^ by
    return diff == 0
```

其次，严禁以秘密数据作为数组查表下标：通用服务器优先调用硬件常数时间密码指令（如 x86 `AES-NI` 与 Armv8 Crypto 扩展）在纯逻辑通路内零查表完成轮变换；无专用指令的嵌入式核则用位切片（Bitslicing，将多组数据的同位比特打包进寄存器并以纯布尔逻辑指令模拟密码电路的技术）替代内存表。最后，严禁将秘密送入执行周期随数值波动的变长指令（如硬件整数除法与非规格化浮点慢路径），大数模约减一律改用固定周期乘法移位替代，并核验最终汇编防止编译器优化悄悄还原条件跳转。

第二层是操作系统、编译器与运行时缓解。为根治 Meltdown，主流内核部署内核页表隔离（Kernel Page-Table Isolation，简称 KPTI，为进程维护两套页表，用户态影子页表剥离内核数据与绝大部分代码映射以切断乱序读内核通路的隔离机制）。尽管进程上下文标识符（Process-Context Identifier，简称 PCID，标记不同地址空间缓存项以避免切页表全量冲刷转译后备缓冲器 TLB 的硬件标签）显著减轻了切换代价，KPTI 在高频系统调用与小包网络转发负载上仍带来约 5% 至 30% 吞吐折损（新款处理器已在硬件内修复该权限竞态）。

针对 Spectre 变体一，全局插入串行化推测屏障（如 `lfence`）性能损耗过高，工程主流采用无分支数组下标位掩码裁剪（如 Linux 的 `array_index_nospec`，长度为 2 的幂时即 `idx & (array_len - 1)`），利用真实数据流依赖在推测路径上强行将越界下标钳位至安全区。针对 Spectre 变体二，编译器部署返回蹦床（Retpoline，将间接跳转改写为受控调用与栈顶改写序列，把返回栈缓冲器 RSB 推测引向无害原地循环直至真实目标就绪的技术），硬件补充间接分支限制推测（IBRS）与上下文切换预测屏障（IBPB）。此外，浏览器推行按站点拆分的进程级站点隔离并降低脚本计时精度，云宿主机关闭跨租户 KSM 同页合并，并在高敏机密实例上禁用跨租户混部同一物理核的同步多线程（Simultaneous Multithreading，简称 SMT，又称超线程，令双硬件线程共享同核 L1 缓存与执行端口的技术）。

第三层深入处理器微结构硬件，直接瓦解无共享内存的冲突探测。空间分区路线以缓存路划分（Way Partitioning，如 Intel 缓存分配技术 Cache Allocation Technology，简称 CAT）与页面着色（Page Coloring）为代表，为高敏域独占分配 LLC 若干路，代价是牺牲弹性共享容量。映射随机化路线以 Moinuddin Qureshi 于 2018 年提出的密码学加密地址缓存（CEASER，在寻址前端嵌入轻量分组密码，用周期性轮换的片内硬件密钥置乱物理地址再取缓存组索引的微结构）为代表[^916-7]，使对手在密钥轮换前无法凑齐稳定冲突驱逐集。学术界亦探索安全推测缓冲微结构，在 ROB 退休确认前屏蔽瞬态加载对共享缓存的可见修改。

## 硬件信任根、度量启动与远程证明

当业务迁移至公有云或大模型托管集群时，宿主机操作系统、Hypervisor 与机房管理员皆站在租户信任边界之外，单靠软件隔离无法抵御特权转储或主板物理探针。重建远端信任必须以不可篡改的芯片硅片本身为支点，建立覆盖启动链与运行态的硬件证明闭环，架构如下图所示。

![从掩膜 Boot ROM 与 eFuse 硬件信任根出发，驱动安全启动逐级验签与 TPM 2.0 平台配置寄存器单向扩展，再结合远端随机挑战数 Nonce 完成防重放远程证明的完整闭环。](fig/trusted_boot_attest.svg){width=92%}

信任起点必须是固化在硅片内部的硬件信任根（Hardware Root of Trust，出厂即不可篡改的最小初始验证代码与根密钥载体）。首级启动验证代码在流片阶段永久蚀刻进片上掩膜启动只读存储器（Boot ROM，出厂后连芯片厂商亦无法借软件改写的只读区），厂商根公钥摘要与芯片唯一根密钥种子则烧断在一次性可编程电子熔丝（eFuse，通过电流物理熔断永久固化比特的片上存储单元）中。上电复位首条指令固定取自 Boot ROM，延伸出安全启动与度量启动两套互补机制。

安全启动（Secure Boot，如 UEFI Secure Boot）负责事前准入阻断：Boot ROM 用 eFuse 根公钥核验主板固件签名，主板固件验签引导加载器，引导加载器再验签内核与驱动，任一环节篡改导致验签失败即当场拒启。但安全启动既挡不住云方合法签名的调试版内核，也防不住利用合法旧签名脆弱镜像发动的降级回滚攻击（Rollback Attack）。

为此，可信计算引入侧重不可逆取证的度量启动（Measured Boot，在移交控制权前逐级计算代码哈希并单向记录进受保护硬件寄存器的机制），硬件载体常为独立可信平台模块（Trusted Platform Module，简称 TPM 2.0，专用防篡改安全芯片）或片内安全协处理器。TPM 内设一组 32 B（SHA-256 宽度）平台配置寄存器（Platform Configuration Registers，简称 PCR）。硬件严禁任何特权软件直接覆写 PCR（除整机复位清零外），仅允许调用单向链式扩展运算：第 $k-1$ 级加载器跳转至第 $k$ 级镜像 $\text{code}_k$ 前，计算摘要 $H(\text{code}_k)$ 并扩展更新

$$\text{PCR}_{k} = H\bigl(\text{PCR}_{k-1} \parallel H(\text{code}_{k})\bigr)$$

其中 $\parallel$ 表示字节串拼接，$H$ 为抗碰撞与抗原像密码学哈希函数。因哈希不可逆且拼接对先后次序敏感，即便加载的是恶意内核，它接管系统后既无法抹除已记下的自身摘要，也无法在计算上构造伪造扩展碰撞回干净官方镜像的预期值，调换加载顺序同样会因雪崩效应改变摘要。

将本地度量证据转化为远方租户可验证的数学凭据依赖远程证明（Remote Attestation，芯片用宿主机不可导出的硬件私钥签署当前度量值与远端随机挑战数，向验证者证实远端真硅片正运行预期代码的协议）。协议分四步：第一，验证者发送高熵一次性随机挑战数（Nonce）；第二，宿主机软件将 Nonce 转交芯片安全引擎请求证明报告；第三，硬件在片内读取 PCR 摘要（或飞地代码度量哈希 `MRENCLAVE`），拼接 Nonce 后用不可导出的硬件证明私钥签名，连同芯片厂商根证书链发回；第四，验证者依次核验厂商证书链真伪（排除纯软件伪造）、确认 Nonce 与刚发挑战一致（阻断历史报告重放）并比对度量哈希与公开可复现编译基准值，全数通过后再注入业务密钥。度量启动扩展 `tpm_pcr_extend_chain` 与证明校验 `verify_attestation_quote` 实现如下所示。

```python
def tpm_pcr_extend_chain(stages: list[bytes]) -> bytes:
    """从全零初始态出发，按顺序执行不可逆单向扩展 PCR_new = H(PCR_old || H(stage))。"""
    pcr = b"\x00" * 32
    for code in stages:
        stage_hash = hashlib.sha256(code).digest()
        pcr = hashlib.sha256(pcr + stage_hash).digest()
    return pcr


def verify_attestation_quote(
    hw_attest_key: bytes, quote_pcr: bytes, quote_nonce: bytes, quote_sig: bytes,
    expected_pcr: bytes, expected_nonce: bytes,
) -> bool:
    """远端验证者核验挑战随机数新鲜性、硬件证明签名以及启动链与飞地度量哈希。"""
    payload = quote_pcr + quote_nonce
    expected_sig = hmac.new(hw_attest_key, payload, hashlib.sha256).digest()
    sig_ok = hmac.compare_digest(quote_sig, expected_sig)
    return sig_ok and ct_bytes_eq(quote_pcr, expected_pcr) and ct_bytes_eq(quote_nonce, expected_nonce)
```

## 可信执行环境演进与客观安全边界

在共享云宿主机上，租户需要处理器硬件直接划出连宿主机内核与 Hypervisor 都无权窥探和篡改的隔离特区，即可信执行环境（Trusted Execution Environment，简称 TEE，云产业界亦称机密计算 Confidential Computing，依托硬件内存加密、访问控制与远程证明保护运行中代码与数据的隔离环境）。现代 TEE 历经三代架构演进，TCB 收缩对比与客观边界如下图所示。

![可信执行环境三代架构演进：进程级飞地、机密虚拟机与机密加速器的可信计算基范围与硬件机理对比，以及面对内部漏洞、受控信道与可用性的三大安全边界。](fig/tee_tcb_evolution.svg){width=92%}

第一代是进程级用户态飞地，代表为 Intel 软件防护扩展（Software Guard Extensions，简称 SGX）[^916-8]与移动双世界隔离 Arm TrustZone。SGX 在进程地址空间内开辟加密飞地（Enclave），依托片上内存加密引擎（Memory Encryption Engine，简称 MEE）与飞地页面缓存（Enclave Page Cache，简称 EPC）运作：代码与数据仅在芯片寄存器和片上缓存中为明文，硬件严禁宿主机内核与 Hypervisor 访读；缓存行写回片外 DRAM 时由 MEE 实时加密并更新默克尔完整性哈希树（Merkle Integrity Tree，以树状哈希检验全量密文完整性以防篡改与旧块重放的防线）。SGX 将租户 TCB 极致压窄至芯片加精简飞地代码，但遗留软件需手工拆分重构，无特权态系统调用跨界切换与早期受限 EPC 换页代价高昂。

第二代将隔离粒度扩至整台客户机，即虚拟机级机密计算，支柱架构为 AMD 安全加密虚拟化之安全嵌套分页（SEV-SNP）、Intel 可信域扩展（Trust Domain Extensions，简称 TDX）与 Arm 机密计算架构（CCA）。内存控制器为每台机密虚拟机分配专属硬件临时 AES 密钥线速透明加密全部物理页，宿主机 Hypervisor 只见密文；为防恶意 Hypervisor 篡改物理页映射制造指针混叠，AMD SEV-SNP 维护硬件独占的反向映射表（Reverse Map Table，简称 RMP，逐页核验物理页归属唯一性与权限一致性的硬件表），Intel TDX 由经严格审计的轻量 TDX 模块执行同等仲裁。机密虚拟机免改代码即可运行完整 Linux 与容器，代价是客户机自身内核重新计入租户 TCB。

第三代面向大模型异构算力演进为机密加速器与机密图形处理器（GPU，如 NVIDIA H100 Confidential Computing）。私有模型权重与用户提示词驻留于高带宽显存（HBM）并经 PCIe 与 NVLink 互连流转。机密 GPU 内置独立信任根与证书，启动时与机密 CPU 虚拟机双向证明并协商会话密钥，开启硬件防火墙阻断宿主机驱动通过直接内存访问（Direct Memory Access，简称 DMA，外设绕过处理器直接读写内存的硬件通路）窥探显存；跨暴露 PCIe 总线的每次张量搬运均先用硬件加速的关联数据认证加密（Authenticated Encryption with Associated Data，简称 AEAD，同时保障机密性与完整性的加密模式，如 AES-GCM）封装并附防重放计数器，经 GPU 片上引擎验签解密后入显存计算，NVLink 亦可叠加线速加密。三代架构核心权衡如下表所示。

| TEE 演进形态与代表 | 硬件保护粒度 | 租户 TCB 组成 | 核心硬件机理 | 主要工程权衡 |
| --- | --- | --- | --- | --- |
| 进程级飞地（Intel SGX / Arm TrustZone） | 进程内受保护代码与数据区 | 芯片硬件 + 精简飞地代码 | 片上 MEE 加密 + 默克尔完整性树或双世界隔离 | TCB 极窄，但需重构拆分应用，跨界系统调用开销大 |
| 机密虚拟机（AMD SEV-SNP / Intel TDX / Arm CCA） | 整台客户机物理内存与虚拟核 | 芯片硬件 + 客户机 OS 与应用 | 虚拟机专属线速内存加密 + RMP 或 TDX 模块防重映射 | 免改代码无缝托管容器与数据库，但客户机内核计入 TCB |
| 机密加速器（NVIDIA H100 CC 等机密 GPU） | 机密 CPU 虚机 + GPU 显存与互连 | CPU/GPU 芯片 + 客户机与推理栈 | 双向硬件证明 + 禁宿主 DMA + PCIe / NVLink 线速 AEAD | 覆盖大模型权重与提示词全链路，引入跨总线加解密延迟 |

工程落地必须正视 TEE 的三条客观安全边界。第一，TEE 不消除内部软件漏洞：若受保护代码含缓冲区溢出或释放后重用缺陷，对手借合法加密通道送入畸形载荷即可在围墙内劫持控制流。第二，TEE 仍面临受控信道攻击（Controlled-Channel Attack，掌控页表与中断的不可信宿主机主动清零飞地页表存在位，逐页记录 4 KiB 缺页异常序列以无噪声还原飞地秘密的确定性侧信道）[^916-9]及缓存与瞬态攻击（如 Foreshadow），高敏飞地仍须遵守常数时间与访存位置无关规范。第三，TEE 只保护机密性与完整性而不保可用性，宿主机随时可停调线程或切断机柜电源。

## 硅片物理安全原语与存储数据残留

继续下探至半导体制造与存储器件物理层，微观涨落与物理惯性呈现两面性：工艺随机偏差与热噪声可化作抗物理开盖的硬件安全原语，而电容电荷弛豫与闪存异地更新则会遗留漫长数据残留。差分功耗分析与两类硅片内生原语机理如下图所示。

![物理差分功耗分析（DPA）按猜测子密钥分组求电流均值差提取密钥，以及 6T-SRAM 物理不可克隆函数结合辅助数据纠错导出根密钥、硬件 TRNG 经自检播种 CSPRNG 的原语架构。](fig/power_puf_trng.svg){width=92%}

烧录在 eFuse 中的静态根密钥面对物理侵入式对手仍具风险，对手可将断电芯片酸蚀开盖并用扫描电镜直读熔丝形貌。物理不可克隆函数（Physical Unclonable Function，简称 PUF，利用纳米制造中不可控、不可复刻的微观工艺偏差为每颗芯片赋予唯一物理指纹响应的安全原语）[^916-10]破解了静态存盘困局：同一晶圆相邻硅片因掺杂原子离散分布与栅氧厚度原子级波动，每颗晶体管天生带有独一无二的阈值电压偏差 $\Delta V_{\text{th}}$。

量产最广的是静态随机存取存储器物理不可克隆函数（SRAM PUF，另有仲裁器 PUF 与环形振荡器 PUF）。未初始化六晶体管（6T）SRAM 单元由两个对称交叉耦合反相器构成：断电时内部零电荷无密钥痕迹；上电电压爬升瞬间，左右反相器在亚稳态（Metastability，数字电路处于 0 与 1 临界平衡态并受微小偏差牵引倒向稳态的过程）竞赛，工艺失配令多数单元稳定偏向固定极性，涌现出每颗芯片唯一的初始比特图谱。

密码密钥要求 100% 绝对确定，而受高低温（零下 40 至 125 摄氏度）、电压纹波与老化影响，同一芯片每次上电的原始 SRAM 指纹通常带 2% 至 8% 位错率。芯片因此采用模糊提取器（Fuzzy Extractor，借公开纠错辅助数据从带噪物理指纹稳定重构确定性满熵密钥的机制）。出厂注册时，芯片产生随机种子 $S$，经纠错码（Error-Correcting Code，简称 ECC，借冗余校验位检测并自动纠正比特翻转的编码，如 BCH 码或重复码）编为码字 $C = \text{ECC}(S)$，与初始指纹 $R_{\text{enroll}}$ 异或生成公开辅助数据 $W = C \oplus R_{\text{enroll}}$ 存入片外普通闪存。每次上电读取带环境噪声 $E$ 的当次响应 $R' = R_{\text{enroll}} \oplus E$，片内计算

$$R' \oplus W = (R_{\text{enroll}} \oplus E) \oplus (C \oplus R_{\text{enroll}}) = C \oplus E$$

只要翻转数落在纠错半径内，片内译码器即剥离 $E$ 精确还原 $S$ 并哈希导出确定性根密钥，用毕覆写 SRAM 指纹区，实现上电再生、断电零密钥存盘。

定量核算 6T-SRAM PUF 特性：跨芯片方面，任取两颗不同硅片指纹的归一化汉明距离期望值为 $\mu_{\text{inter}} \approx 50\%$，无撞钥风险。片内重现性方面，设极端工况单比特翻转率 $p_e = 4\% = 0.04$，若跳过纠错直取 128 位原始单元作 AES-128 密钥，零翻转成功概率仅为

$$P_{\text{raw\_ok}} = (1 - p_e)^{128} = 0.96^{128} \approx 0.00537 = 0.54\%$$

改用 7 重重复码（128 位种子占 896 位即 112 B 阵列与 112 B 辅助数据，每组多数表决容错 3 位）后，单组失败（4 位及以上翻转）概率骤降至

$$P_{\text{blk\_fail}} = \sum_{k=4}^{7} \binom{7}{k} p_e^k (1 - p_e)^{7 - k} \approx 35 \times 0.04^4 \times 0.96^3 \approx 7.93 \times 10^{-5}$$

整枚 128 位密钥单次重构成功率跃升至 $(1 - P_{\text{blk\_fail}})^{128} \approx 98.99\%$；量产芯片进一步级联代数 BCH 码（仅占 2 至 4 Kibit 片内 SRAM），即可在 15% 老化误码下把重构失效率压至 $10^{-9}$ 以下。模糊提取器还原根密钥的 `puf_fuzzy_reconstruct` 实现如下所示。

```python
def puf_fuzzy_reconstruct(noisy_bits: list[int], helper_bits: list[int], rep: int = 7) -> bytes:
    """结合公开纠错辅助数据消除 SRAM PUF 上电热噪声漂移，无持久化存盘还原芯片根密钥。"""
    codeword = [nb ^ hb for nb, hb in zip(noisy_bits, helper_bits)]
    secret_bits = [
        1 if sum(codeword[i : i + rep]) > rep // 2 else 0
        for i in range(0, len(codeword), rep)
    ]
    packed = bytes(
        sum(secret_bits[i + b] << b for b in range(8))
        for i in range(0, len(secret_bits), 8)
    )
    return hashlib.sha256(packed).digest()
```

与追求输出恒定的 PUF 互补的是要求每次采样彻底不可预测的硬件真随机数发生器（True Random Number Generator，简称 TRNG，从电阻热噪声、二极管散粒噪声或环形振荡器相位抖动采集物理香农熵的专用电路）。合规片上 TRNG（支撑如 `RDSEED` 与 `RDRAND` 指令）在采样后串联在线健康自检（防电磁锁定或冷冻失活）与密码学熵压缩调理器，将白化后的满熵种子持续注入密码学安全伪随机数发生器（Cryptographically Secure Pseudo-Random Number Generator，简称 CSPRNG，以短真随机种子扩展出计算不可预测高速比特流的密码算法）及内核熵池。

转向敏感数据销毁时，存储介质物理惯性会暴露数据残留（Data Remanence，数据断电或逻辑删除后仍滞留于硬件单元并可被事后恢复的现象），DRAM 与 NAND 闪存两类残留机理及密码学防线如下图所示。

![存储介质数据残留与密码学防线：上半部为 DRAM 低温断电电荷残留引发的冷启动攻击与硬件全内存加密防线，下半部为 NAND FTL 异地更新明文滞留与自加密盘销毁主钥密码学擦除原理。](fig/remanence_crypto_erase.svg){width=92%}

主存 DRAM 依靠微小电容存电，64 ms 刷新规范仅针对 85 摄氏度满载最坏工况；常温断电电荷可留数秒，且半导体漏电流随低温指数骤减。J. Alex Halderman 等人于 2008 年演示的冷启动攻击（Cold Boot Attack，借低温制冷延长 DRAM 断电电荷保持时间并物理转储内存以恢复全盘加密主密钥的攻击）表明[^916-11]，向锁屏或待机机器内存条喷洒制冷剂降至零下 50 摄氏度后断电，数分钟内仍可保持逾 99% 比特；换插主板或冷启微型转储程序镜像内存，借助 AES 轮密钥扩展表的代数冗余即可在数秒内纠错还原磁盘主钥。治本方案是硬件全内存总线加密（如 Intel TME 与 AMD SME），主存恒存密文，唯一解密密钥驻留于芯片触发器，复位或掉电即在纳秒级清零。

在外部存储侧，基于 NAND 闪存的固态盘（Solid-State Drive，简称 SSD）受“按页编程、按大块擦除、严禁原地覆写”约束，控制器运行闪存转换层（Flash Translation Layer，简称 FTL，动态维护逻辑块地址 LBA 至物理闪存页映射并执行磨损均衡与异地更新的固件）。对普通未加密 SSD 的机密文件覆写全零时，FTL 不会原地擦写旧明文页 `P0`，而会分配空白新页 `P1` 写全零并更新映射表，旧页 `P0` 仅标失效留待后台垃圾回收[^916-12]，拆焊芯片直读物理页仍可找回原始明文。

现代自加密固态盘（Self-Encrypting Drive，简称 SED，遵循 TCG Opal 等规范内置线速硬件加密引擎的固态盘）与移动存储全面采用密码学擦除（Cryptographic Erasure，数据落盘伊始即全盘硬件加密，销毁时仅物理清零几十字节介质主加密密钥便令全盘及残留旧页瞬间永久不可解密的机制）。设备启用之初由片上 TRNG 生成 32 B（256 比特）介质主加密密钥（Media Encryption Key，简称 MEK），控制器以硬件 `AES-256-XTS` 实时加密每一写入页，使物理颗粒与超额配置区永不落明文。退役或回收时毫秒级清零并随机化这 32 B 主钥，数太字节现存数据与历史残留密文即同步永久作废。模拟 FTL 异地更新残留与密码学擦除的 `SimpleFTLDrive` 实现如下所示。

```python
class SimpleFTLDrive:
    """模拟闪存转换层异地更新物理页残留与销毁主加密密钥的密码学擦除。"""

    def __init__(self, encrypted: bool = False, mek: bytes = b"") -> None:
        self.encrypted = encrypted
        self.mek: bytes | None = mek if encrypted else None
        self.phys_pages: list[tuple[int, bytes]] = []
        self.l2p: dict[int, int] = {}

    def write_lba(self, lba: int, data: bytes) -> None:
        pid = len(self.phys_pages)
        stored = _xor_keystream(self.mek, pid, data) if self.encrypted and self.mek else data
        self.l2p[lba] = pid
        self.phys_pages.append((pid, stored))
```

至此，被动观测型硬件侧信道防线与可信硬件架构已形成完整闭环。当对手更进一步，通过高频反复激活 DRAM 同一行对相邻物理单元施加电磁读干扰、在不触碰目标地址的前提下主动隔空翻转内核页表比特时，硬件安全将在下一小节转入主动故障注入与高可靠容错体系。

[^916-1]: Paul Kocher、Joshua Jaffe 与 Benjamin Jun 于 1999 年在 CRYPTO 发表论文《Differential Power Analysis》，提出对大量芯片瞬态功耗曲线实施统计均值差分以逐字节恢复密钥的方法。

[^916-2]: Paul C. Kocher 于 1996 年在 CRYPTO 发表奠基论文《Timing Attacks on Implementations of Diffie-Hellman, RSA, DSS, and Other Systems》，证明模幂与签名实现中私钥相关耗时差足以还原完整私钥。

[^916-3]: Dag Arne Osvik、Adi Shamir 与 Eran Tromer 于 2006 年在 CT-RSA 发表论文《Cache Attacks and Countermeasures, the Case of AES》，提出无需共享内存的 Prime+Probe 组冲突缓存攻击并提取内核 AES 密钥。

[^916-4]: Yuval Yarom 与 Katrina Falkner 于 2014 年在 USENIX Security 发表论文《FLUSH+RELOAD, a High Resolution, Low Noise, L3 Cache Side-Channel Attack》，利用共享只读页与 `clflush` 实现单缓存行低噪声跟踪。

[^916-5]: Moritz Lipp 等人于 2018 年在 USENIX Security 发表论文《Meltdown, Reading Kernel Memory from User Space》，揭示用户态乱序读内核页与特权异常退休竞态漏洞并推动内核部署 KPTI。

[^916-6]: Paul Kocher 等人于 2019 年在 IEEE S&P 发表论文《Spectre Attacks, Exploiting Speculative Execution》（2018 年 1 月公开），阐明分支预测器与 BTB 诱导越界推测并借缓存时序泄密的机理。

[^916-7]: Moinuddin K. Qureshi 于 2018 年在 MICRO 发表论文《CEASER, Mitigating Conflict-Based Cache Attacks via Encrypted-Address and Remapping》，提出周期性轮换硬件密钥加密映射缓存组以瓦解冲突驱逐集。

[^916-8]: Victor Costan 与 Srinivas Devadas 于 2016 年在 IACR Cryptology ePrint Archive 发表长文《Intel SGX Explained》（2016/086），系统剖析 SGX 飞地生命周期、片上 MEE 默克尔树与威胁边界。

[^916-9]: Yuanzhong Xu、Weidong Cui 与 Marcus Peinado 于 2015 年在 IEEE S&P 发表论文《Controlled-Channel Attacks, Deterministic Side Channels for Untrusted Operating Systems》，证明恶意内核借清零页表跟踪缺页序列即可无噪声窃取 SGX 飞地秘密。

[^916-10]: Blaise Gassend、Dwaine Clarke、Marten van Dijk 与 Srinivas Devadas 于 2002 年在 ACM CCS 发表奠基论文《Silicon Physical Random Functions》，将制造工艺涨落引发的微观门延迟差异形式化为硅片 PUF。

[^916-11]: J. Alex Halderman 等人于 2008 年在 USENIX Security 发表论文《Lest We Remember, Cold-Boot Attacks on Encryption Keys》，实证揭示 DRAM 低温断电电荷残留并成功提取全盘加密主密钥。

[^916-12]: Michael Wei 等人于 2011 年在 USENIX FAST 发表实证研究《Reliably Erasing Data From Flash-Based Solid State Drives》，拆焊实测商用 SSD 证明 FTL 异地更新会使传统单文件覆写留下可恢复明文页。

## 参考来源

| 来源类型 | 文献、标准或课程章节 | 核心技术内容与核实要点 |
| --- | --- | --- |
| 侧信道奠基 | Paul C. Kocher，《Timing Attacks on Implementations of Diffie-Hellman, RSA, DSS, and Other Systems》，CRYPTO，1996 年；Paul Kocher, Joshua Jaffe, Benjamin Jun，《Differential Power Analysis》，CRYPTO，1999 年 | 算法耗时侧信道、平方乘模幂私钥泄漏以及基于大量瞬态功耗曲线统计均值差分的差分功耗分析奠基理论 |
| 缓存侧信道 | Dag Arne Osvik, Adi Shamir, Eran Tromer，《Cache Attacks and Countermeasures, the Case of AES》，CT-RSA，2006 年；Yuval Yarom, Katrina Falkner，《FLUSH+RELOAD》，USENIX Security，2014 年 | 无需共享内存的组冲突 Prime+Probe 探测、依托共享只读页与 `clflush` 的单缓存行 Flush+Reload 及软件 AES 查表漏洞 |
| 瞬态执行漏洞 | Moritz Lipp 等，《Meltdown, Reading Kernel Memory from User Space》，USENIX Security，2018 年；Paul Kocher 等，《Spectre Attacks, Exploiting Speculative Execution》，IEEE S&P，2019 年 | 乱序加载与页表特权异常退休竞态、分支预测器与 BTB 毒化越界推测、ROB 架构回滚遗留缓存足迹及 KPTI / 下标掩码缓解 |
| 体系结构教材 | John L. Hennessy, David A. Patterson，《Computer Architecture, A Quantitative Approach》（第 6 版），Morgan Kaufmann，2017 年；Jakub Szefer，《Principles of Secure Processor Architecture Design》，Morgan & Claypool，2018 年；Moinuddin K. Qureshi，《CEASER》，MICRO，2018 年 | 存储层次延迟、超标量乱序与推测微结构、缓存路划分（CAT）与密码学加密地址随机化缓存（CEASER）安全权衡 |
| 可信硬件与课程 | Victor Costan, Srinivas Devadas，《Intel SGX Explained》，IACR ePrint 2016/086，2016 年；Yuanzhong Xu 等，《Controlled-Channel Attacks》，IEEE S&P，2015 年；MIT 6.858 / 6.5660《Computer Systems Security》与 ETH Zurich《Hardware Security》课程讲义 | 硬件信任根、TPM 2.0 度量启动 PCR 单向扩展、防重放远程证明、进程飞地（SGX）、机密虚拟机（SEV-SNP / TDX / CCA）、机密 GPU 与缺页受控信道边界 |
| 物理原语与残留 | Blaise Gassend 等，《Silicon Physical Random Functions》，ACM CCS，2002 年；J. Alex Halderman 等，《Lest We Remember, Cold-Boot Attacks on Encryption Keys》，USENIX Security，2008 年；Michael Wei 等，《Reliably Erasing Data From Flash-Based Solid State Drives》，USENIX FAST，2011 年 | 硅片 PUF 工艺涨落与模糊提取器纠错重构、DRAM 低温断电电荷残留冷启动攻击、NAND 闪存 FTL 异地更新明文滞留与自加密盘密码学擦除 |
