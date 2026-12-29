# 高效视频、三维与生成模型

当视觉感知与内容生成从单张静态二维图像扩展至高清连续视频流、自动驾驶三维物理空间以及多步迭代生成模型时，张量维度与网络前向调用次数会发生组合式膨胀。一段时长 5 秒、每秒 24 帧（取 $121$ 帧）、分辨率为 $720 \times 1280$ 的高清视频，即便先经过二维空间 $8$ 倍下采样并按 $2 \times 2$ 网格切分为词元（token，视觉或序列模型中的最小切块表示单元），潜空间词元总数依然高达 $4.356 \times 10^5$ 个，单层全局时空自注意力的成对交互次数攀升至 $1.90 \times 10^{11}$ 量级。如果该视频由扩散模型（diffusion model，学习逆向去噪轨迹从高斯白噪声逐步迭代还原清晰样本的生成框架）或流匹配（flow matching，学习确定性速度场将噪声分布平滑搬运至数据分布的生成方法）合成，百亿参数的去噪主干还必须沿时间步串行执行数十至上百次完整前向评估。在三维新视角合成中，隐式神经辐射场（neural radiance field，简称 NeRF，用连续网络将三维空间坐标与观测方向映射为颜色与体积密度的场景表示方法）同样需要沿画面两百万个像素投射的每条视线采样近两百个空间点，逐点调用多层感知机（multilayer perceptron，简称 MLP，由全连接线性层与逐元素非线性激活串联的基础模块），单帧触发近四亿次网络求值而使帧率低于 1 帧每秒。

化解高维时空与多步迭代算力膨胀的核心切入点，是充分挖掘物理信号内在的时空连续性、表面几何稀疏性与去噪轨迹平滑性。自然视频相邻帧间隔仅三四十毫秒，静态背景高度重合；真实三维场景的有效几何仅分布于物体外表面薄壳，逾九成立体空间为空白空气；扩散去噪轨迹在中段平缓演进，相邻步深层特征高度相似。下文统一以乘加运算（multiply-accumulate，简称 MAC，一次乘法与一次加法组成的基础算术操作）度量单次前向计算量，并以函数求值次数（number of function evaluations，简称 NFE，生成单个样本过程中调用去噪主干执行完整前向传播的总次数）度量串行迭代步数，依次剖析视频理解、三维感知、单图生成对抗与自回归建模、扩散加速以及长视频流式生成的轻量化机理。

## 高效视频理解

设二维视觉骨干在单帧上的中间特征图尺寸为 $C \times H \times W$，输入扩展为 $T$ 帧连续视频片段后，激活张量扩充至 $T \times C \times H \times W$。早期三维卷积网络（3D convolutional network，如 C3D 与膨胀三维卷积网络 inflated 3D ConvNet，简称 I3D，使用同时跨越时间帧与二维平面的立体卷积核提取时空局部模式）直接将二维卷积核 $k_h \times k_w$ 扩张为三维卷积核 $k_t \times k_h \times k_w$。单层参数量随之膨胀为二维骨干的 $k_t$ 倍，在 $T$ 帧片段上的总乘加运算量达到单帧二维网络的 $T \cdot k_t$ 倍（当 $k_t = 3$、$T = 32$ 时激增至 $96$ 倍），大容量三维激活张量在片外显存与片上缓存间反复搬运也会迅速耗尽内存带宽。

消减三维卷积开销的第一步是时空分解卷积（spatiotemporal factorized convolution，代表架构为 $R(2+1)\text{D}$，将三维立体卷积拆解为二维空间卷积与一维时间卷积的串联结构）。承接 6.3.3 的低秩分解思路，$R(2+1)\text{D}$ 先逐帧独立施加 $1 \times k_h \times k_w$ 二维空间卷积提取平面几何特征，再沿时间轴对同一空间坐标施加 $k_t \times 1 \times 1$ 一维时间卷积聚合跨帧演化；空间与时间子层间额外增加的一道非线性激活使单块非线性阶数翻倍，兼顾了参数压缩与动作识别精度。

进一步审视核长为 $3$ 的一维时间卷积可以发现，其运算由沿时间轴将 $t-1, t, t+1$ 三帧特征移位对齐与跨通道线性加权求和两步构成。既然紧随其后的二维卷积本身就会执行密集的跨通道线性组合，只要在进入二维卷积前先把一小部分通道沿时间轴向前或向后平移一帧，后续标准二维卷积便能顺带完成跨帧特征融合。Ji Lin 等人据此提出了时间移位模块（temporal shift module，简称 TSM，通过沿时间轴重排部分通道数据使二维卷积在零额外参数与零额外乘加运算下捕获时序运动线索）[^636-lin-2019]，数据通路如下图所示。

[^636-lin-2019]: 时间移位模块（TSM）由 Ji Lin、Chuang Gan 与 Song Han 于 2019 年在《TSM: Temporal Shift Module for Efficient Video Understanding》（ICCV 2019）中提出，在不增加模型参数与浮点乘加运算的前提下赋予二维骨干时序建模能力，并支持低延迟在线流式推理。

![时间移位模块在残差支路内将小部分通道沿时间轴前移或后移一帧，借后续标准二维卷积在零额外参数与零额外乘加运算下完成跨帧运动特征融合。](fig/tsm_shift.svg){width=88%}

设输入包含 $T$ 帧与 $C$ 个通道，选定折叠除数 `fold_div`（常取 $4$ 或 $8$，单向移位通道数 $\text{fold} = C / \text{fold\_div}$）。离线双向模式将前 $\text{fold}$ 个通道正向平移一帧以读入过去第 $t-1$ 帧特征（首帧空缺填零），将次 $\text{fold}$ 个通道反向平移一帧以读入未来第 $t+1$ 帧特征（末帧空缺填零），其余主体通道维持当前第 $t$ 帧不变。下面的 `temporal_shift_module` 函数实现了支持离线双向与在线单向因果切换的通道时间移位。

```python
def temporal_shift_module(frames, fold_div=4, bidirectional=True):
    """沿时间轴对部分通道执行零参数局部移位，输入形状为 [T][C]。"""
    num_t, num_c = len(frames), len(frames[0])
    fold = num_c // fold_div
    out = [list(frame) for frame in frames]
    for t in range(num_t):
        for c in range(fold):
            out[t][c] = frames[t - 1][c] if t > 0 else 0.0
        if bidirectional:
            for c in range(fold, 2 * fold):
                out[t][c] = frames[t + 1][c] if t + 1 < num_t else 0.0
    return out
```

工程落地必须遵守两项约束。第一是残差内嵌位置，若在主干直连路径上原地覆盖移位，被移走的通道会丢失当前帧空间特征并破坏二维预训练权重兼容性；将移位置于残差支路内部构成 $Y = X + \mathcal{F}(\text{TSM}(X))$，可借恒等跳跃连接 $X$ 完整保留当前帧全通道空间表征，由残差支路专职补充时序变化。第二是实时因果性，自动驾驶与增强现实等在线流式场景在时刻 $t$ 无法获取未来第 $t+1$ 帧，必须置 `bidirectional=False` 切换至单向因果模式，每层仅用容量为 $1 \times \text{fold} \times H \times W$ 的微小片上缓冲暂存上一帧部分通道，新帧到达时零未来信息泄露、单帧级延迟即时输出结果。

在 6.2.6 介绍的视频多模态大语言模型（video multimodal large language model，简称 Video-LLM，将视频帧编码为视觉词元序列并送入大语言模型执行跨模态推理的系统）中，若视觉编码器对 $128$ 帧视频每帧输出 $256$ 个图像块词元，总计 $32768$ 个视觉词元会引发超过十亿次成对预填充自注意力开销。高效视频多模态架构通过帧级与词元级两级滤除压缩上下文，先依据镜头切换边界或查询语义相关性执行关键帧稀疏采样，再度量相邻帧同位置图像块的余弦相似度或像素帧差，对高相似度静止背景块执行跨帧动态词元合并，仅保留首帧完整基准背景词元与后续运动前景增量词元，常可削减七成以上视觉词元而不损细粒度问答精度。

## 高效三维感知

激光雷达与深度相机采集的原始三维数据是散落在连续坐标系中的无序点云（point cloud，由数万至数十万个表面反射点坐标与反射属性组成的无序集合）。主流三维表示在空间复杂度与硬件访存行为上的对比归纳如下表所示。

| 三维表示形式 | 底层数学组织结构 | 空间复杂度与几何保真度 | 加速器显存访问与算子执行特性 |
|---|---|---|---|
| 稠密三维体素网格 | 规则四维张量 $V \times V \times V \times C$ | 随分辨率呈 $O(V^3)$ 立方级增长，粗网格存在量化截断 | 地址连续规整，可直接调用高吞吐三维规则卷积核 |
| 无序三维点云集合 | 坐标与特征集合 $\{(p_i, f_i)\}_{i=1}^N$ | 随采样点数呈 $O(N)$ 线性增长，保留精确浮点坐标 | 逐点独立变换访存连续，局部近邻搜索引发随机访存 |
| 鸟瞰图二维网格 | 水平俯视张量 $H_{\text{BEV}} \times W_{\text{BEV}} \times C$ | 沿垂直高度轴折叠降维，对齐地面行驶与规划空间 | 完全复用高效二维卷积与窗口注意力，便于多源融合 |
| 显式三维高斯椭球 | 带协方差与不透明度的三维高斯集合 | 表面细节自适应加密，空白空气区域零存储与零计算 | 免除逐光线网络求值，基于屏幕图块光栅化超百帧渲染 |

对照前两项基础表示可见早期三维感知的两难困境。若将点云量化为稠密体素（voxel，即 volumetric pixel，将三维空间均匀剖分为规则立方体单元的离散网格），当网格边长分辨率 $V$ 从 $32$ 提升至 $256$ 时，体素总数按立方律从 $3.28 \times 10^4$ 激增 $512$ 倍至 $1.68 \times 10^7$，且物体外表面薄壳之外逾 $90\%$ 的体素皆为空白空气，稠密卷积算力浪费严重。若改用以 PointNet++ 为代表的纯点集网络，虽将存储压至 $O(N)$ 且零量化误差，却受困于显存带宽瓶颈。由于无序点列表中空间相邻点的物理内存地址随机散布，每层提取局部几何时都必须运行近邻搜索（nearest-neighbor search，如球查询 ball query 或 $k$ 近邻搜索 $k$-nearest neighbors，简称 $k$-NN，在无序点集中检索每个中心点局部几何邻居的操作）定位索引，再跨全局显存执行非合并随机抓取（random gather），实测动态近邻检索与随机访存往往占据整网延迟的 $80\%$ 以上。

为兼顾点的几何精度与体素的规则内存局部性，Zhijian Liu 等人提出了点与体素卷积网络（Point-Voxel CNN，简称 PVCNN，将无邻居搜索的逐点变换与低分辨率规则体素卷积并行协同的双分支三维感知架构）[^636-liu-2019]，结构如下图所示。

[^636-liu-2019]: 点与体素卷积网络（PVCNN）由 Zhijian Liu、Haotian Tang、Yujun Lin 与 Song Han 于 2019 年在《Point-Voxel CNN for Efficient 3D Deep Learning》（NeurIPS 2019）中提出，揭示了纯点云网络的随机访存瓶颈，确立了逐点多层感知机配合低分辨率体素卷积的三维感知范式。

![点与体素双分支卷积架构将无近邻搜索的逐点连续访存多层感知机与低分辨率规整三维体素卷积并行结合，兼顾锋利几何边缘与高显存带宽利用率。](fig/pvcnn_dual_branch.svg){width=88%}

上方细粒度点分支完全不做跨点近邻查找，仅对顺序排布的点数组运行共享权重的逐点多层感知机，图形处理器（graphics processing unit，简称 GPU）线程束得以按完全合并的内存事务顺序读写显存，以 $O(N)$ 复杂度无损保留锋利几何边缘。下方粗粒度体素分支只需聚合平滑的低频邻域上下文，因而将点特征平均投影至 $16^3$ 或 $32^3$ 低分辨率网格，在数兆字节高速缓存内运行地址规整的三维卷积，再经三线性插值平滑反体素化回原始浮点坐标并与点分支相加融合，以数分之一显存收获数倍实测加速。

在车载多相机与激光雷达融合系统中，鸟瞰图（bird's-eye-view，简称 BEV，将环视图像视锥特征与点云特征统一投影并沿高度维压缩至水平地面俯视网格的空间表示，如 BEVFusion）使下游三维检测分割完全复用高效二维算子。若户外大场景激光雷达分割必须保留 $512^3$ 级高分辨率体素，则采用子流形稀疏卷积（submanifold sparse convolution，仅用哈希表记录非空活跃体素并在原非空站点处激活输出以防多层稀疏退化的三维算子，如 TorchSparse），其哈希规则建表与收集散布矩阵乘核函数将在 7.4.7 详述。

在三维新视角合成领域，隐式神经辐射场沿每条像素视线采样逾百点（多数位于空白空气）逐一查询多层感知机，难以实时交互。Bernhard Kerbl 等人提出的三维高斯泼溅（3D Gaussian Splatting，简称 3DGS，以数百万个显式各向异性三维高斯椭球原语表达场景并依托屏幕分块光栅化实现实时渲染的方法）[^636-kerbl-2023]彻底省去了推理期逐点神经网络求值，两者渲染流水线对比如下图所示。

[^636-kerbl-2023]: 三维高斯泼溅（3DGS）由 Bernhard Kerbl、Georgios Kopanas、Thomas Leimkühler 与 George Drettakis 于 2023 年在《3D Gaussian Splatting for Real-Time Radiance Field Rendering》（SIGGRAPH 2023）中提出，通过显式三维高斯原语与片上共享内存屏幕图块排序光栅化实现了超百帧每秒实时辐射场渲染。

![隐式神经辐射场沿每条像素视线采样逾百点高频查询多层感知机，而显式三维高斯泼溅依托屏幕图块片上深度排序与并行透明度混合实现超百帧每秒实时渲染。](fig/3dgs_tile_raster.svg){width=88%}

每个三维高斯椭球显式存储三维中心位置、定义拉伸朝向的协方差矩阵、不透明度与视角球谐系数，空白空气区零原语分配。渲染时先将视锥内椭球仿射投影至二维平面，将屏幕划分为 $16 \times 16$ 像素图块，在片上共享内存内对各图块相交高斯做快速基数深度排序，再由近及远并行做透明度混合并在累积透射率趋零时早停截断遮挡椭球，将 $1080\text{p}$ 高清场景渲染帧率从不足 1 帧每秒推升至逾 100 帧每秒。

## 高效 GAN 与自回归图像生成

高分辨率视觉生成解码器需逐层上采样输出 $512 \times 512$ 至 $1024 \times 1024$ 像素特征图，单次前向常耗费数十至上百吉次乘加运算。对于生成对抗网络（generative adversarial network，简称 GAN，由生成器合成样本并与判别器对抗博弈以拟合真实数据分布的生成框架），直接套用通道剪枝极易打破博弈平衡而诱发模式坍塌。高效 GAN 压缩框架（如 GAN Compression 与 Anycost GAN）结合 6.3.4 的一次训练全能弹性超网与 6.3.2 的中间层特征蒸馏，由冻结大教师生成器向多通道宽度权重共享的学生超网提供稳定中间特征与伪标签监督，并配合可微数据增强（differentiable augmentation，简称 DiffAugment，对真假样本同步施加可微几何色彩变换以抑制判别器过拟合的技术），将生成器乘加量压缩 $9$ 至 $20$ 倍且支持预览调用窄子网、定稿切换全宽子网。

在交互式草图编辑与局部重绘中，用户单笔修改面积常不足全图的 $10\%$，朴素引擎重算整张高清图浪费了九成以上算力。Muyang Li 等人提出的空间稀疏增量生成引擎（spatially sparse incremental generative engine，简称 SIGE，利用线性算子分配律仅在非零差分活跃分块上计算特征增量并累加回历史缓存的局部更新推理引擎）[^636-li-2022]消除了静态背景重复计算，流程如下图所示。

[^636-li-2022]: 空间稀疏增量生成引擎（SIGE）由 Muyang Li、Ji Lin、Chenlin Meng、Stefano Ermon、Song Han 与 Jun-Yan Zhu 于 2022 年在《Efficient Spatially Sparse Inference for Conditional GANs and Diffusion Models》（NeurIPS 2022）中提出，通过分块收集非零编辑差分执行紧凑卷积并散布累加回原缓存，大幅加速了交互式局部图像编辑。

![空间稀疏增量生成引擎在局部图像编辑中仅收集包含非零输入差分的活跃分块执行紧凑小批次卷积，并将增量结果散布累加回预存的原图激活缓存。](fig/sige_sparse_edit.svg){width=88%}

设原图在某卷积层的输入与已缓存输出分别为 $X_{\text{orig}}$ 与 $Y_{\text{orig}} = W * X_{\text{orig}} + b$，局部编辑后新输入为 $X_{\text{edit}}$，输入差分为 $\Delta X = X_{\text{edit}} - X_{\text{orig}}$。由线性卷积分配律（偏置 $b$ 已含于 $Y_{\text{orig}}$ 内无需重加）可得

$$Y_{\text{edit}} = W * (X_{\text{orig}} + \Delta X) + b = Y_{\text{orig}} + W * \Delta X$$

为避免细粒度散乱像素破坏访存连续性，SIGE 将特征图划分为规整小分块，仅收集分块及外扩半核宽感受野光环内含非零差分的活跃分块，打包为紧凑小批次调用稠密卷积核算出增量 $W * \Delta X$，再散布累加回缓存对应位置，并对后续逐点激活仅在还原后的活跃块上求值。下面的 `sige_sparse_conv1d_update` 函数展示了一维三点卷积核下的分块稀疏增量更新。

```python
def sige_sparse_conv1d_update(orig_x, edited_x, kernel, cached_out, block_size=4, eps=1e-9):
    """仅对包含非零编辑差分的活跃空间分块执行增量卷积并累加回原缓存特征。"""
    n = len(orig_x)
    diff_x = [b - a for a, b in zip(orig_x, edited_x)]
    out = list(cached_out)
    active_blocks, active_macs = 0, 0
    for start in range(0, n, block_size):
        end = min(n, start + block_size)
        if any(abs(diff_x[idx]) > eps for idx in range(max(0, start - 1), min(n, end + 1))):
            active_blocks += 1
            for i in range(start, end):
                dl = diff_x[i - 1] if i > 0 else 0.0
                dr = diff_x[i + 1] if i + 1 < n else 0.0
                out[i] += kernel[0] * dl + kernel[1] * diff_x[i] + kernel[2] * dr
                active_macs += 3
    return out, active_blocks, round(1.0 - active_macs / (3 * n), 4)
```

以长度 $n = 64$、分块尺寸 $4$（共 $16$ 块）的序列为例，局部修改下标 $21$ 与 $22$ 时算上左右光环仅激活第 $6$ 个分块（下标 $20$ 至 $23$），乘加运算从全量 $192$ 次降至 $12$ 次，零数值误差省去 $93.75\%$ 算力。

在基于向量量化变分自编码器（vector-quantized variational autoencoder，简称 VQ-VAE，将连续图像量化映射为离散码本索引网格的自编码器；及其高清改进型 VQGAN）的视觉自回归路线中，传统光栅扫描按从左到右、从上到下顺序将 $16 \times 16$ 二维词元网格展平逐个预测，必须串行运行 $256$ 步主干前向，并行算力严重闲置。掩码生成图像 Transformer（masked generative image Transformer，简称 MaskGIT，利用双向注意力在十余步内按置信度分批并行揭开掩码词元的解码方案）虽缩短了步数，却因放弃单向因果掩码而每步重算全图，无法复用键值缓存（key-value cache，简称 KV cache，在因果自回归解码时保存历史步注意力键值矩阵以免重复投影的显存缓冲机制）。

Keyu Tian 等人提出的视觉自回归建模（visual autoregressive modeling，简称 VAR，将生成次序重构为由低分辨率向高分辨率递进的“下一尺度预测”，兼顾同尺度整图并行生成与跨尺度因果键值缓存复用的自回归架构）[^636-tian-2024]化解了这一矛盾，步数对比如下图所示。

[^636-tian-2024]: 视觉自回归建模（VAR）由 Keyu Tian、Yi Jiang、Zehuan Yuan、Bingyue Peng 与 Liwei Wang 于 2024 年在《Visual Autoregressive Modeling: Scalable Image Generation via Next-Scale Prediction》（NeurIPS 2024）中提出，以由粗到细下一尺度并行预测将图像自回归串行步数压缩数十倍并保留键值缓存复用。

![传统光栅扫描自回归需串行运行数百步逐个预测二维词元，而视觉自回归按尺度由粗到细在同一尺度内整图并行解码并跨尺度复用历史键值缓存。](fig/var_next_scale.svg){width=88%}

VAR 将图像表示为分辨率逐级递增的 $K$ 张多尺度残差词元图 $(r_1, \dots, r_K)$，联合分布分解为 $\prod_{k=1}^{K} p(r_k \mid r_1, \dots, r_{k-1})$。第 $k$ 步解码时，同一尺度图 $r_k$ 内部开放双向注意力单步并行预测全部 $h_k \times h_k$ 个词元，不同尺度间保持严格单向因果以全程复用历史键值缓存。下面的 `var_multiscale_schedule` 函数核算了串行步数缩减倍率。

```python
def var_multiscale_schedule(scales):
    """对比由粗到细多尺度下一尺度并行解码与传统逐词元光栅扫描的串行步数。"""
    serial_steps_var = len(scales)
    total_multiscale_tokens = sum(s * s for s in scales)
    final_grid_tokens = scales[-1] * scales[-1]
    return {
        "var_steps": serial_steps_var,
        "raster_steps": final_grid_tokens,
        "var_total_tokens": total_multiscale_tokens,
        "step_reduction": round(final_grid_tokens / serial_steps_var, 2),
    }
```

对 $9$ 级尺度序列 $(1, 2, 3, 4, 6, 8, 10, 13, 16)$ 核算，累计词元数虽为 $655$ 个，但串行主干调用从光栅扫描的 $256$ 步锐减至 $9$ 步（缩减 $28.44$ 倍）；结合连续潜表示与轻量扩散采样头的混合自回归架构（如 MAR 与 HART）更进一步消除了离散码本量化误差。

## 高效扩散模型

扩散与流匹配推理延迟由总函数求值次数 $N_{\text{NFE}}$ 与单步主干耗时 $T_{\text{step}}$ 相乘决定，即 $T_{\text{total}} \approx N_{\text{NFE}} \times T_{\text{step}}$。即便去噪扩散隐式模型（denoising diffusion implicit model，简称 DDIM，借助确定性非马尔可夫更新公式跳步采样的经典方法）将采样从 $1000$ 步降至 $50$ 步，文生图系统为保证复杂语义对齐仍需启用无分类器引导（classifier-free guidance，简称 CFG，在每个时间步同步评估带条件 $c$ 与空条件 $\varnothing$ 双路预测并按系数 $w > 1$ 线性外推的引导机制）

$$\tilde{\epsilon}_\theta(x_t, t, c) = \epsilon_\theta(x_t, t, \varnothing) + w \cdot \big(\epsilon_\theta(x_t, t, c) - \epsilon_\theta(x_t, t, \varnothing)\big)$$

双路前向使 $50$ 个采样步实际耗费 $N_{\text{NFE}} = 100$ 次主干求值。高效扩散算法沿单步主干压缩与采样步数压缩双路推进，核心原理如下图所示。

![高效扩散模型在单步主干侧以 16 比特低秩旁路吸收离群值释放 4 比特张量核吞吐，并在采样步数侧借指数积分求解与引导轨迹蒸馏将百次求值压至单路数步。](fig/diffusion_dual_accel.svg){width=88%}

在压降单步耗时 $T_{\text{step}}$ 侧，系统从潜空间降维、线性主干与低比特量化三层协同优化。第一，传统变分自编码器（variational autoencoder，简称 VAE，将高维像素图像编码至低维连续潜空间并解码重建的自编码器）仅作 $8$ 倍空间下采样，在 $1024 \times 1024$ 图像上经 $2 \times 2$ 切块送入扩散 Transformer（Diffusion Transformer，简称 DiT，以潜空间切块序列上的自注意力 Transformer 作为去噪主干的架构）后仍达 $4096$ 个词元；深度压缩自编码器（deep compression autoencoder，简称 DC-AE，引入残差空间到通道恒等捷径避免深层下采样信息坍塌的高倍自编码器）将空间压缩率推升至 $32$ 至 $64$ 倍，使潜词元数骤降至 $256$ 至 $64$ 个。第二，线性扩散架构（如 Sana）以 $O(N)$ 核函数线性注意力配合深度卷积前馈网络取代二次方自注意力。第三，针对输入 $x_t$ 从白噪声演化至清晰特征时各层激活分布跨时间步剧烈漂移的难题，Q-Diffusion 通过跨时间步均匀抽样校准稳住 8 比特精度；面向百亿参数 DiT 的奇异值分解低秩吸收量化（singular value decomposition quantization，简称 SVDQuant，在通道平滑后从权重剥离出轻量 16 比特低秩旁路吸收离群值，使残差主矩阵稳定运行在 4 比特张量核上的量化方法）[^636-li-2025]将平滑后权重 $\hat{W}$ 拆解为秩 $r = 32$ 的 16 比特低秩分支 $L_1 L_2$ 与残差主矩阵 $R = \hat{W} - L_1 L_2$，计算 $X W \approx (\hat{X} R)_{4\text{-bit}} + (\hat{X} L_1) L_2$。低秩旁路以不足主矩阵 $2\%$ 的融合计算开销剥离了尖锐离群峰，使残差矩阵与激活顺畅运行于 4 比特整数（INT4）或 4 比特浮点（FP4）张量核，在 120 亿参数 DiT 上省显存逾 $3.5$ 倍并提速逾 $3$ 倍。

[^636-li-2025]: SVDQuant 由 Muyang Li、Yujun Lin、Zhekai Zhang 等人于 2024 年在《SVDQuant: Absorbing Outliers by Low-Rank Components for 4-Bit Diffusion Models》（ICLR 2025）中提出，借助轻量 16 比特低秩旁路吸收离群值实现了大型扩散 Transformer 的高保真 4 比特权重量化与激活量化。

在压降求值次数 $N_{\text{NFE}}$ 侧，免训练路线依托概率流常微分方程（probability flow ordinary differential equation，简称 PF-ODE，与随机扩散过程保持相同边际概率分布的确定性连续轨迹微分方程）。Cheng Lu 等人提出的扩散概率模型快速求解器（diffusion probabilistic model solver，简称 DPM-Solver，利用概率流方程右端精确线性漂移项与非线性网络预测项分离的半线性结构加速采样的指数积分器）[^636-lu-2022]解析求出线性漂移积分，并对换元至对数信噪比空间后的光滑网络项作二阶或三阶泰勒展开，零重训即可将采样压至 $10$ 至 $20$ 步。更激进的 $1$ 至 $4$ 步实时生成则联合无分类器引导蒸馏与少步轨迹蒸馏，引导蒸馏先将引导系数 $w$ 编码为条件向量注入学生网络，单次前向直接拟合双路引导外推输出以省去一半求值；随后通过步长迭代折半的渐进蒸馏、强制同一轨迹任意时刻状态一步直映干净起点 $f_\theta(x_t, t) = x_0$ 的一致性模型（consistency model，基于概率流轨迹自洽约束训练一步或少步直出样本的生成模型）[^636-song-2023]，或借助真实与生成分布得分散度消除单步模糊伪影的分布匹配蒸馏（distribution matching distillation，简称 DMD，结合得分分布匹配与对抗损失的单步蒸馏框架），将双路 $100$ 次求值压缩至单路 $1$ 至 $4$ 次求值。针对超高分辨率单样本多卡低延迟场景，分布式分块并行扩散（distributed patch diffusion，代表系统为 DistriFusion，将特征图切块分派至多卡并异步复用上一去噪步跨卡键值特征以隐藏通信延迟的并行方案）进一步突破了单卡算力边界。

[^636-lu-2022]: DPM-Solver 由 Cheng Lu、Yuhao Zhou、Fan Bao、Jianfei Chen、Chongxuan Li 与 Jun Zhu 于 2022 年在《DPM-Solver: A Fast ODE Solver for Diffusion Probabilistic Model Sampling in Around 10 Steps》（NeurIPS 2022）中提出，借助半线性结构指数积分器实现了免训练十步级扩散快速采样。

[^636-song-2023]: 一致性模型（Consistency Models）由 Yang Song、Prafulla Dhariwal、Mark Chen 与 Ilya Sutskever 于 2023 年在《Consistency Models》（ICML 2023）中提出，利用概率流轨迹自洽约束确立了一步至数步快速生成的蒸馏与独立训练框架。

## 高效视频生成

在长视频扩散生成（如 Sora、CogVideoX、HunyuanVideo 与 Wan 等视频 DiT 架构）中，高空间分辨率、长帧数与数十步去噪三重开销叠加。现代高效视频生成系统通过下图所示的四级协同加速流水线将算力需求拉回实用边界。

![现代长视频扩散系统串联三维因果变分自编码器时空降维、时空稀疏注意力、跨去噪步调制漂移残差缓存以及因果分块量化键值流式解码四级优化。](fig/video_dit_pipeline.svg){width=88%}

第一级是联合压缩时间与空间的三维因果变分自编码器（3D causal variational autoencoder，简称 3D Causal VAE，在二维空间下采样的同时沿时间轴利用只看历史帧的因果三维卷积执行时间下采样的时空潜编码器），通常实施 $4 \times 8 \times 8 = 256$ 倍时空体积压缩。其设计遵循两条准则，其一是首帧独立编码，输入 $T = 1 + 4k$ 帧时第 $0$ 帧独立映射为 $1$ 个潜帧、后续每 $4$ 帧合为 $1$ 个潜帧（共 $T_{\text{lat}} = 1 + (T - 1)/4$ 潜帧），使静态单图与视频共享同一潜空间混合预训练；其二是全链路时间因果卷积填充，消除分段编解码边界闪烁并支持流式提前解码。

第二级是视频 DiT 注意力拓扑降维。设经 $2 \times 2$ 切块后的潜帧数为 $T_{\text{lat}}$、单帧空间潜词元数为 $S_{\text{lat}}$，全三维稠密自注意力成对复杂度为 $(T_{\text{lat}} S_{\text{lat}})^2$，而交替执行帧内空间注意力与跨帧同坐标时间注意力的时空分解注意力将复杂度降为 $T_{\text{lat}} S_{\text{lat}}^2 + S_{\text{lat}} T_{\text{lat}}^2$。下面的 `video_vae_attention_budget` 函数以原始像素直接作 $2 \times 2$ 切块的时空词元数 `raw_tokens` 为基准，核算了这两级降维的缩减倍数。

```python
def video_vae_attention_budget(num_frames, height, width, vae_t=4, vae_hw=8, patch_hw=2):
    """核算三维因果 VAE 时空压缩与时空分解注意力带来的词元数及词元对缩减倍数。"""
    raw_tokens = num_frames * (height // patch_hw) * (width // patch_hw)
    t_lat = 1 + (num_frames - 1) // vae_t
    s_lat = (height // (vae_hw * patch_hw)) * (width // (vae_hw * patch_hw))
    lat_tokens = t_lat * s_lat
    full_3d_pairs = lat_tokens * lat_tokens
    factorized_pairs = t_lat * (s_lat * s_lat) + s_lat * (t_lat * t_lat)
    return {
        "raw_tokens": raw_tokens,
        "lat_tokens": lat_tokens,
        "token_compression": round(raw_tokens / lat_tokens, 2),
        "vae_attn_reduction": round((raw_tokens * raw_tokens) / full_3d_pairs, 1),
        "factorized_saving": round(full_3d_pairs / factorized_pairs, 2),
    }
```

在 $65$ 帧、$512 \times 512$ 分辨率视频上，原始切块词元达 $4259840$ 个；经三维因果 VAE 压缩至 $17 \times 1024 = 17408$ 个潜词元（压缩 $244.71$ 倍）后，全三维注意力成对交互量骤降 $59881.0$ 倍，叠加时空分解注意力可再省 $16.72$ 倍。为兼顾剧烈对角运动建模与硬件实测速度，前沿架构还广泛采用对齐底层 FlashAttention 矩阵块尺寸的三维滑动图块稀疏注意力（如 STA），每个三维局部图块仅关注时空近邻窗口而整块跳过逾 $70\%$ 的远距近零块。

第三级是免训练跨去噪步深层特征复用缓存。视频 DiT 深层残差在去噪首尾剧烈变化以确立构图与雕刻细节，而在中段平缓区相邻步高度相似。Feng Liu 等人提出的时间步嵌入自适应缓存（timestep embedding adaptive cache，简称 TeaCache，利用入口经时间步嵌入调制后的浅层输入累积相对漂移预估深层残差变化率，动态决定跳过或刷新深层计算的免训练缓存机制）[^636-liu-2025]每步仅度量首层调制输入的相对一阶范数变化并累加，未达阈值 `rel_thresh` 时直接跳过数十层三维注意力复用上一基准步缓存残差，突破阈值时才完整重算并清零累积漂移，核心控制如下方 `adaptive_step_cache_denoise` 函数所示。

[^636-liu-2025]: TeaCache 由 Feng Liu、Shihao Zhang、Xiaofeng Wang 等人于 2024 年在《Timestep Embedding Tells: It's Time to Cache for Video Diffusion Model》（CVPR 2025）中提出，凭入口时间步调制输入漂移自适应复用深层特征，在大型视频 DiT 上实现 $1.6$ 至 $2.5$ 倍免训练加速。

```python
def adaptive_step_cache_denoise(x_init, mod_inputs, deep_block_fn, rel_thresh=0.08):
    """依据邻近去噪步调制输入的累积相对漂移，动态复用或刷新深层残差特征缓存。"""
    x, cached_res, accum_drift, executed = list(x_init), None, 0.0, 0
    for step, cur_mod in enumerate(mod_inputs):
        if step > 0:
            prev = mod_inputs[step - 1]
            num = sum(abs(a - b) for a, b in zip(cur_mod, prev))
            accum_drift += num / (sum(abs(b) for b in prev) + 1e-12)
        if cached_res is None or accum_drift >= rel_thresh:
            cached_res = deep_block_fn(x, cur_mod)
            accum_drift, executed = 0.0, executed + 1
        x = [u + r for u, r in zip(x, cached_res)]
    skipped = len(mod_inputs) - executed
    return x, executed, skipped, round(len(mod_inputs) / executed, 3)
```

第四级面向实时世界模拟与具身交互的流式长视频生成。针对双向全片扩散必须等整段视频去噪结束才能解码首帧的高延迟瓶颈，因果分块自回归视频扩散（causal chunk-wise autoregressive video diffusion，代表架构如 Diffusion Forcing 与 CausVid，把长视频切分为短潜帧块、块内双向去噪并在块间施加单向时间因果掩码的混合架构）利用分布匹配蒸馏出 $2$ 至 $4$ 步去噪的因果学生模型；首块去噪完成即刻经三维因果 VAE 流式解码实现亚秒级首帧响应，同时将历史视频块键值张量压缩为 8 比特或 4 比特量化键值缓存，在恒定显存下支撑每秒 $20$ 帧以上的持续交互合成。

至此，第 6 章完整构建了从深度神经网络基础（6.1）、大语言与多模态基础模型（6.2）到模型压缩与高维时空生成加速（6.3）的算法版图。纵览全节可以看到，无论是 4 比特低秩吸收量化，还是点体素双分支、局部编辑分块更新与视频三维图块稀疏注意力，算法层的理论乘加缩减唯有转化为内存合并读写与对齐矩阵张量核的块级稠密计算方能兑现物理加速；紧随其后的第 7 章将深入处理器与 AI 加速器硬件、编译图优化及高性能核函数的软硬件执行栈，系统揭示高效算法在物理算力底座上的落地之道。

## 参考来源

| 来源简称 | 文献或课程出处 | 核心技术贡献与本节对应内容 |
|---|---|---|
| Lin et al., ICCV 2019 | Ji Lin, Chuang Gan, Song Han, *TSM: Temporal Shift Module for Efficient Video Understanding*, ICCV 2019 | 残差支路零额外参数与零额外乘加的时间移位模块及在线单向因果视频流识别 |
| Liu et al., NeurIPS 2019 | Zhijian Liu, Haotian Tang, Yujun Lin, Song Han, *Point-Voxel CNN for Efficient 3D Deep Learning*, NeurIPS 2019 | 纯点云网络随机访存瓶颈定量剖析与逐点感知机加低分辨率体素卷积双分支架构 |
| Kerbl et al., SIGGRAPH 2023 | Bernhard Kerbl, Georgios Kopanas, Thomas Leimkühler, George Drettakis, *3D Gaussian Splatting for Real-Time Radiance Field Rendering*, SIGGRAPH 2023 | 显式各向异性三维高斯椭球原语与基于片上共享内存的屏幕图块实时可微光栅化 |
| Li et al., NeurIPS 2022 | Muyang Li, Ji Lin, Chenlin Meng, Stefano Ermon, Song Han, Jun-Yan Zhu, *Efficient Spatially Sparse Inference for Conditional GANs and Diffusion Models*, NeurIPS 2022 | 交互式局部图像编辑中的非零差分活跃块收集、紧凑卷积与散布累加增量引擎 SIGE |
| Tian et al., NeurIPS 2024 | Keyu Tian, Yi Jiang, Zehuan Yuan, Bingyue Peng, Liwei Wang, *Visual Autoregressive Modeling: Scalable Image Generation via Next-Scale Prediction*, NeurIPS 2024 | 由粗到细下一尺度并行预测、跨尺度因果键值缓存复用的视觉自回归生成框架 VAR |
| Lu et al., NeurIPS 2022 | Cheng Lu, Yuhao Zhou, Fan Bao, Jianfei Chen, Chongxuan Li, Jun Zhu, *DPM-Solver: A Fast ODE Solver for Diffusion Probabilistic Model Sampling in Around 10 Steps*, NeurIPS 2022 | 扩散概率流常微分方程半线性结构分解与高阶指数积分免训练十步级快速采样器 |
| Song et al., ICML 2023 | Yang Song, Prafulla Dhariwal, Mark Chen, Ilya Sutskever, *Consistency Models*, ICML 2023 | 概率流轨迹任意时刻一步直映干净起点的自洽一致性蒸馏与少步生成理论框架 |
| Li et al., ICLR 2025 | Muyang Li, Yujun Lin, Zhekai Zhang et al., *SVDQuant: Absorbing Outliers by Low-Rank Components for 4-Bit Diffusion Models*, ICLR 2025 | 轻量 16 比特低秩旁路吸收跨通道离群值的大型扩散 Transformer 4 比特权重量化与激活量化 |
| Liu et al., CVPR 2025 | Feng Liu, Shihao Zhang, Xiaofeng Wang et al., *Timestep Embedding Tells: It's Time to Cache for Video Diffusion Model*, CVPR 2025 | 基于时间步调制输入累积相对漂移判定的视频扩散跨步深层残差自适应复用缓存 TeaCache |
| MIT 6.5940, 2023-2024 | Song Han, *TinyML and Efficient Deep Learning Computing* (MIT 6.5940 Fall 2023-2024 Lecture Notes) | 高效视频理解、三维点体素感知、生成对抗网络弹性蒸馏压缩与扩散模型量化加速课程体系 |
