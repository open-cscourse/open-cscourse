# 微型机器学习与端侧学习

在工业振动探头、可穿戴心电贴片、农田土壤节点与智能家居传感器等物联网（Internet of Things，简称 IoT）终端中，每年出货数百亿颗的计算核心是成本不足一美元、工作功耗仅数毫瓦的微控制器（microcontroller unit，简称 MCU）。与配备数十吉字节高带宽显存的云端加速器或挂载 4 至 12 GB 片外低功耗动态随机存取存储器（low-power dynamic random-access memory，简称 LPDDR DRAM）的移动处理器不同，微控制器省去了高功耗的片外内存控制器与内存管理单元，直接以裸机（bare-metal）方式运行在无操作系统的物理地址空间上。以广泛部署的 ARM Cortex-M7 微控制器 STM32F746 为例，其片上存储仅由 1 MB（按二进制口径 $1\text{ KB} = 1024\text{ B}$，$1\text{ MB} = 1024\text{ KB}$ 记账）的只读闪存（flash memory，简称 Flash）与 320 KB 的静态随机存取存储器（static random-access memory，简称 SRAM）构成，可用读写内存较智能手机骤降四个数量级。即便借助 8 比特整数（INT8）量化将轻量卷积神经网络的全部权重压缩至 600 KB 以内装入 Flash，网络浅层单个输入分辨率为 $160 \times 160$、通道扩张至 96 的倒残差块在推理时仍会产生 $160 \times 160 \times 96 = 2{,}457{,}600\text{ B}$（即 2400 KB）的瞬时激活特征图，叠加跳跃连接必须同时保留的 400 KB 残差输入张量，单层峰值激活需求高达 2800 KB，超出片上 SRAM 物理上限八倍以上。当设备出厂后面临隐私数据不出端与个性化分布自适应诉求时，反向传播训练要求将多层前向中间激活同时驻留在读写内存中直至梯度回传完毕，内存开销更会在此基础上膨胀十倍以上。突破百千字节级非对称存储高墙并在终端原地完成高精度推理与在线微调，构成了微型机器学习（tiny machine learning，简称 TinyML）与端侧学习（on-device learning）的核心技术脉络。

## 微控制器的非对称存储墙与算法系统协同推理

将深度神经网络部署到裸机微控制器上，首要矛盾来自片上存储体系的物理非对称性。微控制器的嵌入式 Flash 具备断电非易失特性，容量通常在 1 MB 至 2 MB 之间，但在运行期只能供处理器核按总线高速读取，无法按字节高频随机改写；对 Flash 的修改必须按数千字节扇区整块擦除后再编程，单次擦写耗时数毫秒且物理寿命仅约一万至十万次，因而只适合存放编译固化的机器码与离线冻结的静态权重。片上 SRAM 支持单周期任意字节读写且无寿命限制，却因六晶体管存储单元面积与漏电功耗高昂而被严格限制在 64 KB 至 512 KB 之间，必须独自承载函数调用栈以及运行期动态读写的全部中间激活张量。只读 Flash 容量比读写 SRAM 大出一个数量级的硬件格局，使峰值读写激活体积取代总参数量成为决定模型能否上板运行的首要硬边界。

![微控制器片上只读 Flash 与狭小读写 SRAM 的非对称容量边界，以及浅层单块扩张特征图超出 SRAM 硬上限八倍以上的定量对比。](fig/mcu_asymmetric_memory.svg){width=92%}

面对严苛的 SRAM 上限，单纯缩减全网输入分辨率与通道宽度会导致严重的表征退化；直接沿用移动端的运行时解释器（runtime interpreter）部署架构又会进一步加剧存储危机。以嵌入式推理框架 TensorFlow Lite Micro 为例，固件在编译时需将解释器主循环及备选算子一并链入 Flash，运行期还必须在 SRAM 中常驻维护计算图拓扑表与张量元数据描述符，仅框架固定开销便常挤占数十千字节内存，且每次算子调用均需动态解析维度与分支。算法结构设计与底层运行时彼此割裂，导致有限的片上资源既被解释器管理开销侵蚀，又无法针对目标芯片的具体存储配比量身定制网络拓扑。

针对这一结构性瓶颈，Ji Lin 与 Song Han 等人在 MCUNet 中提出了算法与系统联合协同设计（algorithm-system co-design）范式，将双阶段神经架构搜索（neural architecture search，简称 NAS）方法 TinyNAS 与免解释器编译生成式推理引擎 TinyEngine 耦合在同一寻优闭环内[^635-mcunet-v1]。在算法侧，不同微控制器的 SRAM 与 Flash 容量跨度数倍，固定单一搜索空间无法适配各类芯片。TinyNAS 在启动训练前先构建涵盖多种分辨率与通道宽度乘子的候选空间池，从每个候选空间随机采样一批满足目标芯片 Flash 与 SRAM 双硬顶的子网，统计其累积浮点运算量（floating-point operations，简称 FLOPs）分布；依据同内存硬顶下可容纳更高有效运算量的拓扑空间具备更高准确率上界的统计规律，TinyNAS 零成本选定最契合目标芯片存储配比的子空间，随后在离线开发主机（以下简称 CPU 主机）上训练一次权重共享超网并执行进化搜索。

[^635-mcunet-v1]: Ji Lin、Wei-Ming Chen、Yujun Lin、John Cohn、Chuang Gan 与 Song Han 在 2020 年神经信息处理系统大会（NeurIPS）发表论文《MCUNet: Tiny Deep Learning on IoT Devices》，提出硬件感知架构搜索 TinyNAS 与编译生成式推理引擎 TinyEngine 的联合协同设计，在 320 KB SRAM 与 1 MB Flash 的商用微控制器上将 ImageNet 顶一分类准确率提升至 70% 以上。

![传统运行时解释器部署的内存损耗与 MCUNet 将 TinyNAS 架构搜索和 TinyEngine 编译期静态引擎耦合寻优的协同闭环。](fig/mcunet_codesign.svg){width=92%}

在系统侧，TinyNAS 进化搜索直接调用 TinyEngine 的编译期静态内存规划器作为准入判据。TinyEngine 在 CPU 主机离线编译阶段读取确定子网的静态计算图，彻底剥离运行时解释器，仅针对实际用到的算子与精确形状生成特化裸机 C 循环，并调用单指令多数据（single instruction, multiple data，简称 SIMD）定点乘累加指令提高吞吐。在内存调度上，TinyEngine 分析全网读写张量从首次写入到最后一次被消费完毕的生存期区间（lifetime interval），通过二维矩形装箱将生存期不重叠的张量排布进单一全局静态数组的不同偏移处。针对倒残差块内占激活内存最大的 $3 \times 3$ 深度可分离卷积（depthwise separable convolution），常规实现须同时开辟完整的 $C$ 通道输入与 $C$ 通道输出两块缓冲区；TinyEngine 利用深度卷积各通道独立运算的正交性实施原地深度卷积（in-place depthwise convolution），仅借助 1 个通道大小的微型暂存区暂存首通道输出，自第 $2$ 通道起每算完一通道便原地覆写前一个已消费完毕的输入通道槽位，将峰值激活从 $2C$ 个通道压至 $C + 1$ 个通道。TinyEngine 将相同网络的峰值 SRAM 削减约三分之二，省出的内存随即在闭环中被 TinyNAS 转化为更高输入分辨率与通道宽度，在 320 KB SRAM 微控制器上首次跨过 ImageNet 识别 70% 准确率的实用门槛。

## 分块局部推理与浅层峰值激活削峰

即便完成了全网生存期装箱与原地深度卷积，只要推理引擎仍遵循算完第 $l$ 层整张特征图再启动第 $l+1$ 层计算的逐层执行（layer-by-layer execution）顺序，分层视觉骨干的激活内存曲线依然呈现极端头重脚轻的失衡分布。网络前 3 至 5 层尚未经历多次步长降采样，高空间分辨率叠加倒残差块的 6 倍通道扩张，使浅层瞬时读写激活峰值比中深层高出四至八倍；当执行流推进至占总层数八成以上的中深层时，超过七成的片上 SRAM 长期处于闲置状态。

为削平浅层高分辨率激活尖峰，Ji Lin 等人在 MCUNetV2 中打破跨层全图同步屏障，提出按空间小块局部推进的分块局部推理（patch-based inference）机制[^635-mcunet-v2]。浅层小核卷积的空间感受野（receptive field）高度局域化，由前端连续 $M$ 层组成的浅层高内存阶段将原始输入 $X^{(0)} \in \mathbb{R}^{H_0 \times W_0 \times C_0}$ 映射为经步长降采样与通道收敛后的紧凑特征图 $X^{(M)} \in \mathbb{R}^{H_M \times W_M \times C_M}$。此时整张 $X^{(M)}$ 体积很小，足以常驻片上 SRAM，真正超限的只是第 $1$ 层至第 $M-1$ 层的全图扩张中间张量。分块推理跳过全尺寸中间张量的实例化，直接将末端目标特征图 $X^{(M)}$ 在空间平面上均匀划分为 $G \times G$ 个高宽各为 $p \times p$ 的互不重叠输出小块。

[^635-mcunet-v2]: Ji Lin、Wei-Ming Chen、Han Cai、Chuang Gan 与 Song Han 在 2021 年神经信息处理系统大会（NeurIPS）发表论文《MCUNetV2: Memory-Efficient Patch-based Inference for Tiny Deep Learning》，提出按空间小块局部推进的分块推理与感受野重分配架构搜索，将浅层峰值激活内存压低 4 至 8 倍，在百千字节内存微控制器上实现了实时多目标检测。

对任意一个 $p \times p$ 输出小块，编译期调度器从第 $M$ 层向第 $0$ 层反向递推每层依赖的局部窗口尺寸。设第 $l$ 层（$1 \le l \le M$）卷积核高宽为 $k_l$、步长为 $s_l$，算出该层有效高宽 $h_l \times w_l$ 所需的前一层局部输入高宽满足

$$h_{l-1} = (h_l - 1)\,s_l + k_l, \qquad w_{l-1} = (w_l - 1)\,s_l + k_l$$

以连续 $M$ 层步长为 $1$、核为 $3 \times 3$ 的无填充卷积阶段为例，从末端 $h_M = w_M = p$ 出发每回退一层窗口高宽各扩 $2$ 个像素，回退 $M$ 层至输入端所需的局部窗口精确为 $(p + 2M) \times (p + 2M)$。运行期引擎每次仅截取这一局部输入窗口送入片上微型缓冲，在缓冲内串行跑完第 $1$ 层至第 $M$ 层，将产出的 $p \times p \times C_M$ 结果填入 $X^{(M)}$ 对应坐标并立即丢弃小块中间激活；待 $G^2$ 个小块拼满整张 $X^{(M)}$ 后，中深层即切回零重复开销的常规逐层推理。两种执行模式的内存分布对比如下图所示。

![逐层全图执行造成的浅层激活越界尖峰，以及分块局部推理沿感受野截取重叠输入小块在片上串行算完浅层多步的削峰流程。](fig/patch_inference.svg){width=92%}

下面的 Python 函数 `layerwise_stage_infer` 与 `patch_based_stage_infer` 给出了逐层全图执行与分块局部推理的对照实现，并统计乒乓双缓冲下的峰值激活元素个数。考察一个 $M = 3$ 层 $3 \times 3$ 卷积组成的浅层阶段，输入尺寸为 $22 \times 22 \times 2$，前两层扩张至 16 通道（尺寸为 $20 \times 20 \times 16$ 与 $18 \times 18 \times 16$），第 3 层收敛回 $16 \times 16 \times 4$ 的紧凑特征图。

```python
def layerwise_stage_infer(x, kernels):
    """传统逐层全图推理，统计乒乓双缓冲机制下的峰值读写激活元素个数。"""
    cur = x
    peak_elems = 0
    for ker in kernels:
        nxt = valid_conv3x3_relu(cur, ker)
        cur_elems = len(cur) * len(cur[0]) * len(cur[0][0])
        nxt_elems = len(nxt) * len(nxt[0]) * len(nxt[0][0])
        peak_elems = max(peak_elems, cur_elems + nxt_elems)
        cur = nxt
    return cur, peak_elems


def patch_based_stage_infer(x, kernels, patch_hw):
    """按空间小块分片局部推进多层推理，消除浅层全图扩张中间激活尖峰。"""
    m_layers = len(kernels)
    h_in, w_in = len(x), len(x[0])
    h_out, w_out = h_in - 2 * m_layers, w_in - 2 * m_layers
    c_out = len(kernels[-1])
    stitched = [[[0.0] * c_out for _ in range(w_out)] for _ in range(h_out)]
    patch_peak = 0
    for r0 in range(0, h_out, patch_hw):
        for c0 in range(0, w_out, patch_hw):
            ph = min(patch_hw, h_out - r0)
            pw = min(patch_hw, w_out - c0)
            # 沿感受野反向截取覆盖当前输出小块所需的重叠输入区域
            cur = [row[c0 : c0 + pw + 2 * m_layers] for row in x[r0 : r0 + ph + 2 * m_layers]]
            for idx, ker in enumerate(kernels):
                nxt = valid_conv3x3_relu(cur, ker)
                c_e = len(cur) * len(cur[0]) * len(cur[0][0])
                n_e = len(nxt) * len(nxt[0]) * len(nxt[0][0])
                # 阶段末层输出直接写入紧凑拼接区，无需额外开辟独立输出块
                step_buf = c_e if idx == m_layers - 1 else (c_e + n_e)
                patch_peak = max(patch_peak, step_buf)
                cur = nxt
            for dr in range(ph):
                for dc in range(pw):
                    stitched[r0 + dr][c0 + dc] = cur[dr][dc]
    out_elems = h_out * w_out * c_out
    return stitched, out_elems + patch_peak
```

定量核算可见，逐层全图模式在第 2 层须同时驻留 $20 \times 20 \times 16 = 6400$ 个输入元素与 $18 \times 18 \times 16 = 5184$ 个输出元素，峰值达 $11{,}584$ 个元素。改用输出块高宽 $p = 4$ 的分块推理后，每个小块回退 $3$ 层截取 $10 \times 10$ 输入窗口，片上局部推进在第 2 层的瞬时工作区仅为 $8 \times 8 \times 16 + 6 \times 6 \times 16 = 1600$ 个元素，加上常驻的末端拼接区 $16 \times 16 \times 4 = 1024$ 个元素，总峰值降至 $2624$ 个元素，在输出逐元素零误差的前提下取得 $4.41$ 倍 SRAM 压缩。由于相邻小块对应的输入窗口存在宽度为 $2M$ 的空间交界重叠带（halo overlap），重叠像素会被重复读取与卷积；MCUNetV2 在搜索中配合感受野重分配，适度收窄浅层分块阶段的核尺寸并在深层逐层阶段增大核尺寸补足全局感受野，将边界重复运算开销压制在总计算量的 10% 以内。依托低比特量化、编译期引擎与分块削峰，微型机器学习已在亚毫瓦常驻语音关键词唤醒（keyword spotting，简称 KWS）、低功耗视觉唤醒词（visual wake words，简称 VWW）与轴承振动异常监测中广泛应用，以微焦耳级本地判别过滤静默背景流。

## 反向传播的激活驻留瓶颈与稀疏通道切片更新

固化在只读 Flash 中的静态模型部署到开放现场后，常遭遇用户口音差异、穿戴电极阻抗漂移或四季光照变化等数据分布偏移（distribution shift）。在医疗家居等高隐私场景或弱网野外环境中，终端必须直接在本地利用新样本微调适应。端侧微调多在设备闲置充电时低频运行，真正的物理硬墙落在反向传播（backpropagation）引发的前向中间激活驻留膨胀上。

考察第 $l$ 层线性或展开卷积变换 $y_l = W_l x_l + b_l$ 及逐元素非线性激活 $x_{l+1} = \sigma(y_l)$，例如修正线性单元（rectified linear unit，简称 ReLU）满足 $\operatorname{ReLU}(y_l) = \max(0, y_l)$。纯推理算出 $x_{l+1}$ 后即可覆写 $x_l$；但在训练反向传播回退至第 $l$ 层时，给定上游预激活梯度 $g_{y_l} = \partial \mathcal{L} / \partial y_l$，链式法则要求计算

$$g_{W_l} = \frac{\partial \mathcal{L}}{\partial W_l} = g_{y_l}\,x_l^\top, \qquad g_{b_l} = \frac{\partial \mathcal{L}}{\partial b_l} = \sum g_{y_l}, \qquad g_{x_l} = \frac{\partial \mathcal{L}}{\partial x_l} = W_l^\top g_{y_l}$$

同时将上游梯度 $g_{x_{l+1}}$ 传过 ReLU 还原 $g_{y_l}$ 时还需读取前向保存的 1 比特二值符号掩码 $\mathbb{I}(y_l > 0)$。由权重梯度式 $g_{W_l} = g_{y_l} x_l^\top$ 可知，只要权重 $W_l$ 参与更新，前向输入激活 $x_l$ 就必须在 SRAM 中一直保存到前向走完全网且反向倒退回第 $l$ 层为止。全量微调的激活缓存由此退化为全网各层激活的累加总和 $\sum_{l=1}^L |x_l|$，连同拷入 SRAM 的可训权重副本，总内存需求较推理陡增六至二十倍。

![全量微调、仅调末端分类头、仅调全网偏置与稀疏层通道更新四类策略在各层的前向激活驻留内容及总训练 SRAM 账本对比。](fig/partial_update_comparison.svg){width=94%}

围绕如何削减这笔前向缓存，常见部分参数更新策略各自存在局限。仅微调末端分类头（head-only tuning）冻结全部骨干层而只调末层 $W_L, b_L$，只需缓存末端池化向量 $x_L$（不足数千字节），但冻结特征难以适应显著领域偏移，准确率常比全量微调跌落 10 至 25 个百分点。仅微调偏置项（bias-only tuning，如 BitFit）利用 $g_{b_l} = \sum g_{y_l}$ 不含 $x_l$ 的性质免存所有卷积输入张量，但为将梯度一路传回第 $1$ 层偏置，前向仍须保存全网隐藏层的 ReLU 门控掩码（浅层高分辨率掩码仍占数十千字节），且一维平移表达受限。大内存设备常用的激活重计算（gradient checkpointing）在微控制器上仅存单张浅层边界检查点特征图便会占满大半 SRAM；而低秩适配（low-rank adaptation，简称 LoRA）将权重增量分解为低秩小矩阵乘积 $\Delta W_l = B_l A_l$，虽能大幅压缩可训参数量，但求下投影矩阵梯度 $\partial \mathcal{L} / \partial A_l = B_l^\top g_{y_l} x_l^\top$ 依然要乘上完整的层输入激活 $x_l^\top$，前向激活缓存体积与全量微调完全相同。为此，Han Cai 等人在 TinyTL 中阐明端侧学习重在减激活的准则，提出冻结高维扩张主干并并联一条经 $2 \times 2$ 平均池化降采样的小通道分组卷积旁路，使反向传播仅需缓存降采样后的微型支路特征图[^635-tinytl]。

[^635-tinytl]: Han Cai、Chuang Gan、Ligeng Zhu 与 Song Han 在 2020 年神经信息处理系统大会（NeurIPS）发表论文《TinyTL: Reduce Memory, Not Parameters for Efficient On-Device Learning》，揭示端侧微调的首要内存瓶颈来自前向保存激活，并提出冻结主干配合降采样轻量残差支路的微调架构。

当微控制器预训练骨干结构固定、不宜外挂旁路模块时，Ji Lin 等人在 MCUNetV3 中提出稀疏层与稀疏张量更新（sparse layer and sparse tensor update），直接在原骨干内按字节性价比挑选可训子集，将端侧视觉训练内存压入 256 KB 以内[^635-mcunet-v3]。该方法依托三条核心规律。第一条规律体现为偏置反传的浅层截断，在中层第 $k$ 层（$1 < k \le L$）停止向更浅层回传梯度后，前 $k - 1$ 层即退化为无状态推理，高分辨率浅层门控掩码开销彻底归零且迁移精度几乎无损。第二条规律体现为跨层性价比异构，倒残差块首层逐点升维卷积的输入是窄瓶颈张量，缓存代价仅为后续 6 倍扩张层的六分之一，且中深层语义层的单位字节精度增益远高于浅层，故仅需稀疏挑选少数高收益层更新权重。

[^635-mcunet-v3]: Ji Lin、Ligeng Zhu、Wei-Ming Chen、Wei-Chen Wang、Chuang Gan 与 Song Han 在 2022 年神经信息处理系统大会（NeurIPS）发表论文《On-Device Training Under 256KB Memory》，提出稀疏层与稀疏输入通道更新、量化感知梯度缩放（QAS）与编译期静态端侧训练引擎（Tiny Training Engine），在 256 KB SRAM 微控制器上实现真机在线训练。

第三条核心规律是权重内部的按输入通道切片更新。设选中卷积层 $W_l \in \mathbb{R}^{C_{\text{out}} \times C_{\text{in}}}$ 做比例为 $r \in (0, 1]$ 的局部更新，若沿输出通道切分权重行，求可训行梯度仍需乘上包含全部 $C_{\text{in}}$ 个通道的完整输入 $x_l$，激活缓存分毫未减；反之，若沿输入通道挑选下标子集 $S \subset \{1, \dots, C_{\text{in}}\}$（$|S| = r C_{\text{in}}$）及其补集 $\bar{S}$ 将权重按列分块为 $W_l = [W_{l,:,S},\; W_{l,:,\bar{S}}]$，把未选中列留在 Flash 中冻结而仅更新选中列 $W_{l,:,S}$，由 $y_l = W_{l,:,S} x_{l,S} + W_{l,:,\bar{S}} x_{l,\bar{S}} + b_l$ 立得可训列梯度为

$$\frac{\partial \mathcal{L}}{\partial W_{l,:,S}} = g_{y_l}\,x_{l,S}^\top$$

上式右端仅依赖被选中的那 $|S|$ 个输入通道切片 $x_{l,S}$。前向传播只需将 $x_{l,S}$ 拷入保存区，其余 $(1 - r) C_{\text{in}}$ 个通道用完即弃；反向继续传递输入梯度 $g_{x_l} = W_l^\top g_{y_l}$ 时只需读取只读 Flash 内的冻结权重加上 SRAM 可训列，无需任何前向激活，从而使激活缓存与可训副本同步缩减至比例 $r$，如下图所示。

![卷积权重按输出通道切分仍须缓存全部输入通道，而按输入通道子集切分使保存激活与可训权重副本同步缩减至比例 r 的代数对比。](fig/input_channel_slicing.svg){width=92%}

离线准备阶段，CPU 主机可测量各候选层在不同通道比例下的边际精度增益 $\Delta \operatorname{Acc}(l, r)$ 与精确字节代价 $\operatorname{Mem}(l, r)$，在线性可加近似下通过分组背包动态规划在片上内存预算 $B_{\text{SRAM}}$ 内最大化累积精度增益，如下列函数 `select_sparse_update_plan` 所示。

```python
def select_sparse_update_plan(candidates, sram_budget):
    """在给定片上内存预算下，利用分组动态规划挑选精度增益最大的稀疏层与通道比例。"""
    by_layer = {}
    for layer_idx, ratio, acc_gain, cost_bytes in candidates:
        by_layer.setdefault(layer_idx, []).append((ratio, acc_gain, cost_bytes))
    dp = {0: (0.0, {})}
    for layer_idx in sorted(by_layer):
        nxt_dp = dict(dp)
        for used_b, (gain_so_far, plan_so_far) in dp.items():
            for ratio, gain, cost in by_layer[layer_idx]:
                nb, ng = used_b + cost, gain_so_far + gain
                if nb <= sram_budget and (nb not in nxt_dp or ng > nxt_dp[nb][0]):
                    nxt_dp[nb] = (ng, {**plan_so_far, layer_idx: ratio})
        dp = nxt_dp
    best_cost, (best_gain, best_plan) = max(dp.items(), key=lambda kv: (kv[1][0], -kv[0]))
    return {"gain": round(best_gain, 4), "cost_bytes": best_cost, "plan": best_plan}
```

以五层微控制器卷积骨干（首层 $64 \times 64$ 分辨率逐级降采样至 10 分类头，激活与权重按 1 字节 INT8 记账）核算，全量微调需保存 $189{,}856\text{ B}$ 激活并驻留 $181{,}498\text{ B}$ 可训权重，合计 $371{,}354\text{ B}$，突破 256 KB 上限；秩为 4 的朴素 LoRA 虽把可训参数压至 $20{,}016\text{ B}$，保存激活仍高达 $189{,}856\text{ B}$；全网偏置微调因浅层门控掩码仍占 $42{,}400\text{ B}$ 缓存。采用第 2 层截断配合第 2 层 25% 输入通道、第 3 层 50% 输入通道的稀疏计划后，总训练内存压低至 $55{,}562\text{ B}$（约 54.3 KB），在小样本迁移中同时抑制了过拟合并取得高准确率。

## 量化感知梯度缩放与编译期静态端侧训练引擎

在裸机微控制器上真正跑通反向传播，还须克服全整数梯度步长失配与自动微分运行时开销两道系统障碍。不同于云端量化感知训练可在显存维护 32 比特单精度浮点（FP32）主权重与 Adam 一二阶动量状态（总开销达 INT8 权重的 12 倍），微控制器可训权重必须直接以 INT8 整数 $q_W \in [-127, 127]$ 驻留 SRAM，偏置以 32 比特整数（INT32）$q_b$ 存放，且只能运行零状态内存的随机梯度下降（stochastic gradient descent，简称 SGD）。

设实数近似权重满足反量化关系 $\hat{W} = s_W q_W$，输入激活满足 $\hat{x} = s_x q_x$，偏置采用与定点乘累加器对齐的联合缩放步长 $s_b = s_W s_x$（即 $\hat{b} = s_W s_x q_b$）。反向核函数直接对整数变量 $q_W, q_b$ 求导时，整数域梯度与连续实数域真实梯度 $g_{\hat{W}} = \partial \mathcal{L} / \partial \hat{W}$、$g_{\hat{b}} = \partial \mathcal{L} / \partial \hat{b}$ 相差一次缩放系数

$$g_{q_W} = \frac{\partial \mathcal{L}}{\partial q_W} = s_W\,g_{\hat{W}}, \qquad g_{q_b} = \frac{\partial \mathcal{L}}{\partial q_b} = s_W s_x\,g_{\hat{b}}$$

若直接按全局学习率 $\eta$ 执行整数减法 $q_W^{\text{new}} \approx q_W - \eta\,g_{q_W}$ 与 $q_b^{\text{new}} \approx q_b - \eta\,g_{q_b}$ 并映射回等效实数空间，会出现二次幂缩放步长

$$\hat{W}^{\text{new}} \approx s_W\,(q_W - \eta s_W g_{\hat{W}}) = \hat{W} - (\eta\,s_W^2)\,g_{\hat{W}}, \qquad \hat{b}^{\text{new}} \approx \hat{b} - (\eta\,s_W^2 s_x^2)\,g_{\hat{b}}$$

由于缩放步长 $s_W, s_x \ll 1$（例如 $s_W = 0.02, s_x = 0.05$）且跨通道剧烈波动，朴素整数更新不仅将权重有效学习率非均匀缩小 $s_W^{-2}$ 倍，更使偏置有效步长相对于权重再缩小 $s_x^{-2} = 400$ 倍，令缺少自适应动量归一化的裸机 SGD 停滞或发散。量化感知梯度缩放（quantization-aware scaling，简称 QAS）利用编译期已知的静态缩放因子，预先为整数权重梯度乘上 $s_W^{-2}$、为整数偏置梯度乘上 $(s_W s_x)^{-2}$，令 $q_W^{\text{new}} = \operatorname{clip}(\lfloor q_W - \eta s_W^{-2} g_{q_W}\rceil, -127, 127)$ 且 $q_b^{\text{new}} = \lfloor q_b - \eta (s_W s_x)^{-2} g_{q_b}\rceil$，使两次缩放精确对消，零额外内存恢复出与 FP32 全精度对齐的更新轨迹，如下列函数 `qas_quantized_sgd_step` 所示。

```python
def qas_quantized_sgd_step(q_w, s_w, q_b, s_x, grad_qw, grad_qb, lr, use_qas=True):
    """对比朴素整数梯度更新与量化感知缩放（QAS）修正后的定点权重偏置更新。"""
    s_b = s_w * s_x
    w_fix = (1.0 / (s_w * s_w)) if use_qas else 1.0
    b_fix = (1.0 / (s_b * s_b)) if use_qas else 1.0
    new_qw = [max(-127, min(127, int(round(q - lr * w_fix * g)))) for q, g in zip(q_w, grad_qw)]
    new_qb = [int(round(q - lr * b_fix * g)) for q, g in zip(q_b, grad_qb)]
    return new_qw, new_qb, [q * s_w for q in new_qw], [q * s_b for q in new_qb]
```

在运行时层面，PyTorch 等通用框架每次迭代在堆内存中动态构建自动微分磁带（autograd tape），攒齐所有参数梯度缓冲区后才统一调用优化器步进。编译期静态端侧训练引擎（Tiny Training Engine，简称 TTE）将框架职责全部前移至 CPU 主机离线编译阶段，通过四步流水线生成零解释器依赖的裸机代码，如下图所示。

![编译期静态端侧训练引擎在 CPU 主机离线阶段依次执行反向图展开、稀疏死节点裁剪、原地即时更新重排与生存期静态装箱的四步流水线。](fig/tte_compile_pipeline.svg){width=94%}

主机编译器第一步离线展开显式符号反向传播图并折叠 QAS 缩放常数；第二步按稀疏更新计划执行死代码消除（dead-code elimination），整块剥离截断点上游的反向死节点及冻结权重梯度节点，并将前向保存算子重写为仅拷贝选中通道切片 $x_{l,S}$；第三步执行算子重排与原地即时更新，在反向回退至第 $l$ 层算出局部权重梯度的下一条语句立即原地改写权重 $q_{W_{l,:,S}}$，既省去跨越全网反向周期的持久权重梯度区，又使激活切片 $x_{l,S}$ 在更新瞬间当即释放供浅层复用；第四步汇总全图读写张量精确生存期完成静态装箱，输出调用微控制器定点 SIMD 乘累加指令（如 Cortex-M7 的 `__SMLAD`）的裸机 C 核函数，较嵌入式通用自动微分库削减 20 倍以上内存并实现数倍提速。

## 端侧流式持续学习与灾难性遗忘抑制

长年部署在现场的端侧设备面对随季节、工况或传感器老化持续演进的非平稳数据流（non-stationary data stream）。受隐私即时销毁规范与百千字节容量限制，历史旧任务 $\mathcal{D}_A$ 的原始样本早已清空，终端在当前时刻只能访问新到达的本地流式样本 $\mathcal{D}_B$。若直接在新样本上做无约束梯度下降，新梯度会大幅覆写维持旧任务判别边界所必需的共享权重，导致数十步内旧任务准确率崩溃至随机水平，即灾难性遗忘（catastrophic forgetting）。围绕如何在百千字节预算内兼顾新知识可塑性与旧知识稳定性，端侧持续学习（continual learning）形成了参数正则固化、冻结交界潜在回放与参数隔离轻量分支三条代表路线，如下图所示。

![端侧流式适应中弹性权重固化正则化、冻结交界处潜在特征回放与参数隔离轻量分支切换三类防灾难性遗忘机制的结构对比。](fig/continual_learning_routes.svg){width=94%}

第一条路线是零样本缓存的参数重要度正则化，代表方法为 James Kirkpatrick 等人提出的弹性权重固化（elastic weight consolidation，简称 EWC）[^635-ewc]。模型在旧任务 $\mathcal{D}_A$ 收敛至极小值锚点 $\theta_A^*$ 后，损失曲面在不同参数维度上的曲率刚度差异悬殊。EWC 在旧任务结束前按模型预测分布计算对数似然梯度的二阶矩，构造对角费舍尔信息矩阵（diagonal Fisher information matrix）$F_i = \mathbb{E}_{x \sim \mathcal{D}_A, y \sim p_{\theta_A^*}(\cdot \mid x)}[(\partial \log p_{\theta_A^*}(y \mid x) / \partial \theta_i)^2]$ 度量第 $i$ 维参数的敏感刚度；学习新任务 $\mathcal{D}_B$ 时附加二次弹性锚定惩罚

$$\mathcal{L}_{\text{total}}(\theta) = \mathcal{L}_B(\theta) + \frac{\lambda}{2} \sum_{i} F_i\,\bigl(\theta_i - \theta_{A,i}^*\bigr)^2$$

使高曲率关键维度被稳固锚定在 $\theta_{A,i}^*$ 附近，引导新任务利用 $F_i \approx 0$ 的平坦冗余维度完成适配。将 EWC 与稀疏层通道更新结合后，冻结在只读 Flash 中的主干天然免疫遗忘，设备只需为数千个稀疏可训参数保存锚点与费舍尔权重，额外存储仅数千字节。下列函数 `estimate_diagonal_fisher` 与 `train_continual_ewc` 演示了这一机制。

[^635-ewc]: James Kirkpatrick 等人在 2017 年《美国国家科学院院刊》（PNAS）发表论文《Overcoming Catastrophic Forgetting in Neural Networks》，提出利用对角费舍尔信息度量旧任务参数曲率敏感度并施加二次锚定惩罚的弹性权重固化（EWC）方法。

```python
def estimate_diagonal_fisher(weights, dataset):
    """在旧任务样本分布上按模型预测分布计算对角费舍尔信息重要度。"""
    fisher = [0.0] * len(weights)
    for x, _ in dataset:
        p = sigmoid(sum(w * xi for w, xi in zip(weights, x)))
        var_y = p * (1.0 - p)
        for i, xi in enumerate(x):
            fisher[i] += var_y * xi * xi
    return [f / len(dataset) for f in fisher]


def train_continual_ewc(w_init, dataset, lr, steps, fisher=None, w_anchor=None, ewc_lambda=0.0):
    """带弹性权重固化（EWC）二次正则惩罚的端侧流式适应更新。"""
    w = list(w_init)
    for _ in range(steps):
        grad = [0.0] * len(w)
        for x, y in dataset:
            err = sigmoid(sum(wi * xi for wi, xi in zip(w, x))) - y
            for i, xi in enumerate(x):
                grad[i] += err * xi / len(dataset)
        if fisher is not None and w_anchor is not None and ewc_lambda > 0.0:
            for i in range(len(w)):
                grad[i] += ewc_lambda * fisher[i] * (w[i] - w_anchor[i])
        w = [wi - lr * gi for wi, gi in zip(w, grad)]
    return w
```

在四维特征两任务顺序流式实验中，旧任务由前两维特征决定类别（收敛后 $F_1, F_2 \gg F_3, F_4$），新任务由后两维特征决定类别但在前两维带有反向漂移干扰。关闭弹性惩罚（取 `ewc_lambda=0.0`）时，新任务干扰直接翻转前两维权重，令旧任务准确率从 100% 跌至 0%；开启 EWC 后高刚度惩罚护住前两维旧判别权重，引导后两维拟合新信号，使新旧任务准确率同时保持 100%。

第二条路线是面向类别增量学习的冻结交界处潜在特征回放（latent replay）[^635-latent-replay]。单一共享分类头不断新增识别类别时，需混入少量历史代表特征校准类间判别超平面，但缓存单张 $128 \times 128 \times 3$ 原始图像就需 48 KB。潜在特征回放利用稀疏训练浅中层冻结、仅深层可训的分界，直接在冻结交界处截取高度降采样后的 INT8 中间激活（例如 $4 \times 4 \times 32$ 张量每样本仅占 512 B，缩小近百倍）存入片上环形缓冲区重放，并省去冻结前段的重复前向计算。第三条路线是参数物理隔离的轻量分支切换，面向用户身份或设备工况显式已知的多场景切换需求，共享只读 Flash 冻结主干，按当前工况动态挂载仅占数十千字节的专属稀疏通道补丁，不同工况参数互不覆写而实现严格零遗忘。从百千字节微控制器上的非对称存储削峰与稀疏激活裁剪，进一步拓展至时空维度与迭代步数大幅扩张的多帧视频理解、三维点云感知与扩散生成模型，在硬件存储带宽与算力边界内消除冗余激活与无效计算将继续构成下一小节的高效模型设计主线。

[^635-latent-replay]: Lorenzo Pellegrini、Gabriele Graffieti、Vincenzo Lomonaco 与 Davide Maltoni 在 2020 年 IEEE/RSJ 智能机器人与系统国际会议（IROS）发表论文《Latent Replay for Real-Time Continual Learning》，提出在冻结浅层交界处缓存紧凑中间特征张量替代原始高维图像回放的实时持续学习机制。

## 参考来源

| 来源类型 | 文献或课程名称 | 核心技术贡献与对应内容 |
|---|---|---|
| 学术论文 | Ji Lin, Wei-Ming Chen, Yujun Lin, John Cohn, Chuang Gan, Song Han, *MCUNet: Tiny Deep Learning on IoT Devices*, NeurIPS 2020 | 微控制器非对称存储约束建模、TinyNAS 硬件定制搜索空间与 TinyEngine 免解释器静态装箱及原地深度卷积协同设计 |
| 学术论文 | Ji Lin, Wei-Ming Chen, Han Cai, Chuang Gan, Song Han, *MCUNetV2: Memory-Efficient Patch-based Inference for Tiny Deep Learning*, NeurIPS 2021 | 打破逐层全图屏障的分块局部推理（patch-based inference）与降低边界重复开销的感受野重分配搜索 |
| 学术论文 | Han Cai, Chuang Gan, Ligeng Zhu, Song Han, *TinyTL: Reduce Memory, Not Parameters for Efficient On-Device Learning*, NeurIPS 2020 | 端侧反向传播前向激活驻留瓶颈定量分析，以及冻结高维主干配合降采样轻量残差支路的微调准则 |
| 学术论文 | Ji Lin, Ligeng Zhu, Wei-Ming Chen, Wei-Chen Wang, Chuang Gan, Song Han, *On-Device Training Under 256KB Memory*, NeurIPS 2022 | MCUNetV3 浅层反传截断、按输入通道稀疏切片更新、量化感知梯度缩放（QAS）与编译期静态端侧训练引擎（TTE） |
| 学术论文 | James Kirkpatrick et al., *Overcoming Catastrophic Forgetting in Neural Networks*, PNAS 2017 | 基于对角费舍尔信息矩阵度量旧任务参数曲率刚度并施加二次弹性惩罚的弹性权重固化（EWC）持续学习算法 |
| 学术论文 | Lorenzo Pellegrini, Gabriele Graffieti, Vincenzo Lomonaco, Davide Maltoni, *Latent Replay for Real-Time Continual Learning*, IEEE/RSJ IROS 2020 | 在冻结主干与可训深层交界处缓存紧凑中间特征张量以替代高维原始图像重放的端侧类别增量学习方法 |
| 大学课程 | Song Han, *MIT 6.5940: TinyML and Efficient Deep Learning Computing*, Massachusetts Institute of Technology | 微型机器学习硬件存储层次、分块局部削峰推理、256 KB 内存端侧训练与编译期图优化整体教学体系 |
