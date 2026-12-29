# 优化器

对一个拥有 $N = 7 \times 10^9$ 个可训练参数（70 亿参数）的深度神经网络而言，反向传播（backpropagation）以约两倍于前向传播的浮点运算量，求出当前批量损失函数 $L(\theta)$ 对全部参数的局部梯度向量 $g_t = \nabla_\theta L(\theta_{t-1}) \in \mathbb{R}^N$。然而局部负梯度 $-g_t$ 仅给出无穷小邻域内损失下降最快的瞬时线性方向，直接沿该方向迈出固定比例步长会立刻落入高维曲率陷阱。多层权重矩阵的连乘复合与词表特征跨越数个数量级的词频分布，将高维损失曲面拉伸成狭长深邃的峡谷，陡峭侧壁方向的二阶曲率常比平缓谷底方向高出 $10^4$ 倍以上。为防参数在陡峭谷壁一步跨过谷底并发散，全局标量步长被迫压得极小，导致参数在两侧陡壁之间来回剧烈折返震荡，沿着通往极小点的平缓谷底却寸步难行，每步只能推进不足万分之一的残余距离。经典数值优化依靠二阶偏导构成的海森矩阵（Hessian matrix，$H = \nabla^2_\theta L(\theta) \in \mathbb{R}^{N \times N}$，记录全部参数对之间的局部曲率）求逆来拉平方向差异；但在 $N = 7 \times 10^9$ 维空间中，仅以 32 位单精度浮点数存储一张稠密海森矩阵就需要 $4 N^2 \approx 1.96 \times 10^{20}$ B（约 $1.96 \times 10^8$ TB），求逆更需 $O(N^3)$ 运算量，根本无法装入任何加速卡显存。现代深度学习优化器（optimizer，根据历史梯度轨迹在线估计方向阻尼与曲率尺度以迭代更新网络参数的核心算法）的全部设计，都是在 $O(N)$ 线性显存或层内轻量小矩阵预算下重建曲率白化与噪声过滤的系统工程。

## 病态曲率峡谷、高维鞍点与动量阻尼加速

在局部极小点 $\theta^*$（满足 $\nabla L(\theta^*) = 0$）邻域内对损失做二阶泰勒展开，局部曲面由对称半正定海森矩阵 $H = \nabla^2 L(\theta^*)$ 近似为二次型

$$L(\theta) \approx L(\theta^*) + \frac{1}{2} (\theta - \theta^*)^\top H (\theta - \theta^*)$$

对 $H$ 做正交特征分解 $H = Q \Lambda Q^\top$，设特征值满足 $0 < \lambda_{\min} = \lambda_1 \le \cdots \le \lambda_N = \lambda_{\max}$，每个特征值 $\lambda_i$ 度量损失沿对应正交主轴弯曲的陡峭程度。执行基础梯度下降（gradient descent）更新 $\theta_t = \theta_{t-1} - \eta \nabla L(\theta_{t-1})$（$\eta > 0$ 为学习率）并投影至特征坐标 $z_t = Q^\top (\theta_t - \theta^*)$，各主轴误差按几何级数独立演化为

$$z_{t, i} = (1 - \eta \lambda_i) z_{t - 1, i} = (1 - \eta \lambda_i)^t z_{0, i}$$

要令所有主轴同时收敛，必须满足 $|1 - \eta \lambda_i| < 1$，曲率最大的最陡峭主轴直接限制了全局学习率上限 $\eta < 2 / \lambda_{\max}$。定义最大与最小特征值之比为条件数（condition number，$\kappa = \lambda_{\max} / \lambda_{\min}$，度量等高线椭球被拉扁的悬殊程度）。当 $\kappa \gg 1$ 时，即便取兼顾最陡轴与最缓轴的理论最优固定步长 $\eta^* = 2 / (\lambda_{\max} + \lambda_{\min})$，最平缓谷底主轴每步的误差保留率仍高达

$$1 - \eta^* \lambda_{\min} = \frac{\kappa - 1}{\kappa + 1} \approx 1 - \frac{2}{\kappa}$$

以条件数 $\kappa = 100$ 的二维病态峡谷 $f(x, y) = 0.5 x^2 + 50 y^2$（缓轴曲率 $\lambda_1 = 1$，陡轴曲率 $\lambda_2 = 100$）为例，稳定步长必须小于 $2 / 100 = 0.02$；取 $\eta = 0.018$ 时，陡轴 $y$ 每步误差乘以 $-0.8$ 在谷壁两侧剧烈锯齿折返，缓轴 $x$ 每步仅乘以 $0.982$，连续走完 100 步仍残留逾 16% 的初始距离，收敛步数随条件数呈 $O(\kappa)$ 线性恶化。

由于陡峭法向梯度每步正负翻转、平缓切向梯度持续同向，波利亚克（Boris Polyak）于 1964 年借用粘滞谷坡滚动重球的物理惯性，提出经典动量法（classical momentum，又称重球法 heavy-ball method）。该算法为每个参数引入速度状态向量 $m_t \in \mathbb{R}^N$（初值 $m_0 = 0$），以衰减系数 $\beta_1 \in [0, 1)$（常取 0.9）对历史梯度做指数滑动平均（exponential moving average，简称 EMA，按指数几何衰减权重融合近期序列观测值的在线滤波机制）

$$m_t = \beta_1 m_{t - 1} + g_t, \qquad \theta_t = \theta_{t - 1} - \eta m_t$$

展开式 $m_t = \sum_{k=0}^{t-1} \beta_1^k g_{t-k}$ 兼顾横向阻尼与纵向加速。在跨谷震荡的陡轴上，相邻正负梯度在加权求和中相互抵消；在方向恒定的谷底缓轴上，同向梯度按等比级数累加放大为单步梯度的 $(1 - \beta_1)^{-1}$ 倍（$\beta_1 = 0.9$ 时放大 10 倍），在二次曲面上将最优收敛步数从 $O(\kappa)$ 压缩至 $O(\sqrt{\kappa})$。

![病态曲率狭长二次峡谷中普通随机梯度下降的跨谷锯齿震荡轨迹与经典动量法的指数滑动阻尼加速轨迹对比。](fig/canyon_momentum.svg){width=92%}

尤里·涅斯捷罗夫（Yurii Nesterov）于 1983 年进一步消除经典动量冲向谷底对侧陡坡时的过冲滞后，提出涅斯捷罗夫加速梯度（Nesterov accelerated gradient，简称 NAG，先沿历史惯性迈出前瞻试探步再在前瞻位置求梯度纠偏的加速一阶方法）[^613-nesterov-1983]

$$m_t = \beta_1 m_{t - 1} + \nabla L(\theta_{t - 1} - \eta \beta_1 m_{t - 1}), \qquad \theta_t = \theta_{t - 1} - \eta m_t$$

超前求导使轨迹在接近对侧曲率抬升区时提前减速（需留意前瞻步也会把陡轴稳定上限略微收紧至 $\eta \lambda_{\max} < (2 + 2\beta_1) / (1 + 2\beta_1)$）。从二阶常微分方程离散化的视角看，参数与速度构成的二维线性动力系统存在欠阻尼振荡与过阻尼迟缓的分界点；在确定性二次峡谷上选取临界阻尼系数 $\beta_1^* = ((\sqrt{\kappa} - 1) / (\sqrt{\kappa} + 1))^2$（在 $\kappa = 100$ 时约为 $0.67$ 至 $0.82$ 区间），恰好能让最陡与最缓两个特征模态以相同的谱半径同步衰减。下面的 `optimize_quadratic_canyon` 函数在 $f(x, y) = 0.5 x^2 + 50 y^2$ 上对各类一阶更新做同起点定量对比。

```python
def optimize_quadratic_canyon(method, steps, lr, beta1=0.9, beta2=0.999, eps=1e-8):
    """在狭长病态峡谷 f(x, y) = 0.5 * x^2 + 50 * y^2 上迭代对比各类一阶优化器。"""
    x, y = 10.0, 1.0
    mx, my, vx, vy = 0.0, 0.0, 0.0, 0.0
    for t in range(1, steps + 1):
        px = x - lr * beta1 * mx if method == "nesterov" else x
        py = y - lr * beta1 * my if method == "nesterov" else y
        gx, gy = px, 100.0 * py
        if method == "sgd":
            x, y = x - lr * gx, y - lr * gy
        elif method in ("momentum", "nesterov"):
            mx, my = beta1 * mx + gx, beta1 * my + gy
            x, y = x - lr * mx, y - lr * my
        elif method == "adam":
            mx, my = beta1 * mx + (1.0 - beta1) * gx, beta1 * my + (1.0 - beta1) * gy
            vx, vy = beta2 * vx + (1.0 - beta2) * gx * gx, beta2 * vy + (1.0 - beta2) * gy * gy
            cb1, cb2 = 1.0 - beta1 ** t, 1.0 - beta2 ** t
            x -= lr * (mx / cb1) / (math.sqrt(vx / cb2) + eps)
            y -= lr * (my / cb1) / (math.sqrt(vy / cb2) + eps)
    return x, y, 0.5 * x * x + 50.0 * y * y
```

从 $(10, 1)$（初始损失 100）迭代 160 步，普通梯度下降取 $\eta = 0.018$ 残余损失仍达 0.150，而经典动量与 `method="nesterov"` 在 $\eta = 0.012, \beta_1 = 0.82$ 下已将损失分别压至 $7.32 \times 10^{-13}$ 与 $6.12 \times 10^{-13}$。

[^613-nesterov-1983]: 深度学习框架为省去前瞻权重副本显存，通常经变量代换将 NAG 等价改写为在当前点求一次梯度 $g_t$ 后直接用 $\beta_1 m_t + g_t$ 更新参数，其前瞻阻尼数学本质与原式完全一致。

除狭长峡谷外，高维非凸损失曲面还遍布鞍点（saddle point，梯度为零 $\nabla L(\theta) = 0$ 但海森矩阵同时含正负特征值的驻点）与宽窄迥异的极小盆地。实测深度网络海森谱分布表明，绝大部分特征值密集簇拥在零点附近，仅有少数对应主导类别或高频词表方向的离群正特征值高高突起；在高维空间中要求全部 $N$ 个特征值同时严格为正极为苛刻，训练途中遭遇的低梯度停滞区绝大多数都是部分维度向上弯曲、部分维度向下倾斜的鞍点。每次抽取 $B$ 个样本近似梯度的随机梯度下降（stochastic gradient descent，简称 SGD，以小批量子集均值梯度替代全数据集梯度的随机优化方法）在此展现出关键统计优势，采样引入的各向异性随机噪声不断扰动驻点附近的参数，一旦扰动分量投射到海森负特征值轴 $\lambda_i < 0$ 上，负曲率便指数级放大偏离并推动轨迹迅速滑离鞍点。

![高维非凸损失曲面上小批量随机噪声辅助逃逸鞍点的负曲率路径，以及尖锐极小值对比平坦极小值在测试分布偏移下的泛化误差差异。](fig/landscape_minima.svg){width=92%}

如上图右侧所示，随机梯度噪声同样影响收敛终点的泛化能力。非凸曲面上常并存训练损失相近的尖锐极小值（sharp minimum，谷壁陡窄、海森特征值大）与平坦极小值（flat minimum，盆地宽阔、海森特征值平缓）。从最小描述长度与贝叶斯后验体积视角衡量，平坦盆地容许参数在较大邻域内微扰而不改变预测输出，编码模型权重所需的有效信息量更低。测试集相对训练集不可避免存在轻微分布偏移，等效于损失曲线在参数轴上发生小幅横向平移；停在尖锐谷底的参数在偏移后会落到陡峭高壁上导致测试误差激增，而适度的小批量噪声强度（正比于学习率与批大小之比 $\eta / B$）使轨迹难以在狭窄尖锐谷中驻留，天然倾向于沉降在抗偏移稳健的平坦极小值盆地中。

## 二阶矩自适应缩放与 Adam 初期偏置校正

动量法依然令全网共享单一标量学习率 $\eta$。但在含十万级离散词嵌入表与数十层残差块的网络中，不同参数维度的梯度幅值天生横跨三四个数量级。以词表容量为 128000 的语言模型为例，常见标点与高频虚词在每个小批量中均高频出现，对应嵌入行向量持续累加出较大梯度；而专业术语或生僻字可能每隔数千步才被抽中一次，大部分迭代步梯度恒为零。与此同时，深层残差网络中不同层级的雅可比连乘尺度亦存在显著分化。若为迁就高频大梯度维度的数值稳定而压低全局标量学习率，稀疏长尾参数在整个训练周期内几乎停滞不前。自适应学习率家族通过逐参数统计历史梯度平方并除以均方根来自动校准各维步幅，经历了三代演进。

第一代自适应梯度算法（adaptive gradient algorithm，简称 AdaGrad，Duchi 等人于 2011 年提出）累加从第 1 步至今的全部历史梯度平方 $r_{t, i} = r_{t-1, i} + g_{t, i}^2$ 并按 $\eta / (\sqrt{r_{t, i}} + \epsilon)$ 缩放步长，显著提速了稀疏特征学习；但在数十万步非凸训练中，单调递增的 $r_{t, i}$ 会令有效学习率过早衰减停滞。第二代均方根传播（root mean square propagation，简称 RMSProp，杰弗里·辛顿于 2012 年提出）将无界累加改为遗忘因子 $\beta_2 \in [0, 1)$ 的指数滑动平均

$$v_t = \beta_2 v_{t - 1} + (1 - \beta_2) g_t \odot g_t, \qquad \theta_t = \theta_{t - 1} - \frac{\eta}{\sqrt{v_t} + \epsilon} \odot g_t$$

其中 $\odot$ 为逐元素乘积。$v_t$ 仅保留近 $(1 - \beta_2)^{-1}$ 步滑动窗口内的梯度平方局部均值，在非平稳曲面上可持续动态调节步长。

![从 AdaGrad 全局累加到 RMSProp 指数滑动窗口的二阶梯度平方统计演进，以及 Adam 零偏置校正双矩自适应步长数据流。](fig/adaptive_adam.svg){width=92%}

第三代自适应矩估计（adaptive moment estimation，简称 Adam，Kingma 与 Ba 于 2015 年提出）融合了一阶动量 $m_t$ 与二阶原始矩 $v_t$，并补上关键的零偏置校正（bias correction，消除指数滑动平均因零初值启动产生的向零低估偏差的归一化修正）

$$m_t = \beta_1 m_{t - 1} + (1 - \beta_1) g_t, \qquad v_t = \beta_2 v_{t - 1} + (1 - \beta_2) g_t \odot g_t$$

从零初值 $m_0 = 0, v_0 = 0$ 展开 $v_t = (1 - \beta_2) \sum_{k=1}^{t} \beta_2^{t-k} g_k \odot g_k$，在平稳二阶矩假设下取期望并代入等比求和可得

$$\mathbb{E}[v_t] = \mathbb{E}[g \odot g] \cdot (1 - \beta_2) \sum_{k=1}^{t} \beta_2^{t - k} = (1 - \beta_2^t) \, \mathbb{E}[g \odot g]$$

一阶矩同理满足 $\mathbb{E}[m_t] = (1 - \beta_1^t) \mathbb{E}[g]$。在典型配置 $\beta_1 = 0.9, \beta_2 = 0.999$ 下，首步 $1 - \beta_2^1 = 0.001$，若直接用未校正的 $m_1 / \sqrt{v_1}$ 更新，实际步幅会被无端放大 $0.1 / \sqrt{0.001} \approx 3.16$ 倍而引发初期发散。Adam 显式除以 $(1 - \beta_1^t)$ 与 $(1 - \beta_2^t)$ 恢复无偏估计

$$\hat{m}_t = \frac{m_t}{1 - \beta_1^t}, \qquad \hat{v}_t = \frac{v_t}{1 - \beta_2^t}, \qquad \theta_t = \theta_{t - 1} - \eta \frac{\hat{m}_t}{\sqrt{\hat{v}_t} + \epsilon}$$

当某维梯度稳定在非零常数 $c$ 附近时，$\hat{m}_t / \sqrt{\hat{v}_t} \approx \operatorname{sign}(c)$，无论该层原始梯度被深度放大或缩小百倍，单步位移均自动锚定在 $\eta$ 附近；由柯西-施瓦茨不等式可知，经相同或相近衰减率统计的一阶均值绝对值通常受二阶均方根约束，在随机采样噪声剧烈波动、方向频繁反转的维度上，$|\hat{m}_t| \ll \sqrt{\hat{v}_t}$，较低的梯度信噪比促使有效步幅自动向零收缩，构成天然的逐坐标方差门控。分母中的微小正常数 $\epsilon$（单精度常取 $10^{-8}$，混合精度常取 $10^{-6}$）既防零梯度除零溢出，也限定了极静默参数在偶发激活时的最大步长放大上限。

## 解耦权重衰减 AdamW 与混合精度显存账本

早期视觉实验中，带 $L_2$ 正则化的 Adam 测试泛化精度常逊于动量 SGD。Loshchilov 与 Hutter 于 2019 年查明，在自适应分母缩放下，$L_2$ 损失惩罚与按固定比例收缩参数的权重衰减（weight decay）具有截然不同的更新代数。在普通 SGD 中，向损失叠加 $\frac{\lambda}{2} \|\theta\|_2^2$ 使梯度变为 $\tilde{g}_t = \nabla L(\theta_{t-1}) + \lambda \theta_{t-1}$，更新式恰好化为统一比例收缩 $\theta_t = (1 - \eta \lambda) \theta_{t-1} - \eta \nabla L(\theta_{t-1})$。但若将混合梯度 $\tilde{g}_t$ 送入 Adam，正则项不仅污染 $m_t, v_t$，更在更新时被一并除以分母 $\sqrt{\hat{v}_t} + \epsilon$，实际权重衰减项扭曲为

$$\Delta \theta_{t, \text{decay}}^{(L_2)} \approx - \frac{\eta \lambda}{\sqrt{\hat{v}_t} + \epsilon} \odot \theta_{t - 1}$$

频繁接收大梯度的活跃权重拥有很大的 $\sqrt{\hat{v}_t}$，其有效衰减率被分母大幅稀释而近乎失灵；梯度稀疏的参数却因分母极小而遭受过猛抹零。解耦权重衰减自适应矩估计（Adam with decoupled weight decay，简称 AdamW，将比例权重衰减从自适应梯度分母中剥离的一阶优化器）[^613-loshchilov-2019]仅用纯数据损失梯度 $g_t = \nabla L(\theta_{t-1})$ 统计 $m_t, v_t$，同时绕开 $\sqrt{\hat{v}_t}$ 直接按恒定比例收缩权重

$$\theta_t = (1 - \eta \lambda) \theta_{t - 1} - \eta \frac{\hat{m}_t}{\sqrt{\hat{v}_t} + \epsilon}$$

由此全体受控权重享有均匀相对衰减率 $\eta \lambda$，学习率与衰减系数的调参耦合也得以解除，使 AdamW 成为现代大模型预训练的默认底座。划分参数组时还须注意，正的权重衰减（大模型常取 $\lambda = 0.1$）仅施加在全连接、注意力投影与卷积等二维及高维线性变换矩阵上，而层归一化（LayerNorm 或 RMSNorm）的一维缩放增益与各层一维偏置必须显式设为 $\lambda = 0$，避免无谓压缩特征归一化方差与平移自由度。下面的 `adam_vs_adamw_step` 函数对比了两条单步更新路径。

```python
def adam_vs_adamw_step(w, grad, m, v, step, lr, wd, decoupled=True,
                       beta1=0.9, beta2=0.999, eps=1e-8):
    """对比耦合 L2 正则（decoupled=False）与解耦权重衰减 AdamW（decoupled=True）单步更新。"""
    g_eff = grad if decoupled else (grad + wd * w)
    m_new = beta1 * m + (1.0 - beta1) * g_eff
    v_new = beta2 * v + (1.0 - beta2) * g_eff * g_eff
    m_hat = m_new / (1.0 - beta1 ** step)
    v_hat = v_new / (1.0 - beta2 ** step)
    w_decay = (w - lr * wd * w) if decoupled else w
    w_new = w_decay - lr * m_hat / (math.sqrt(v_hat) + eps)
    return w_new, m_new, v_new
```

取 $w = 2.0, \eta = 0.01, \lambda = 0.1$ 且令纯损失梯度为 0，AdamW 在低二阶矩（$v = 10^{-4}$）与高二阶矩（$v = 100$）通道上的衰减量严格相等（均为 $0.002$），而耦合 `decoupled=False` 在高二阶矩通道上被稀释至 $6 \times 10^{-6}$。

[^613-loshchilov-2019]: 主流框架默认保留 $-\eta \lambda \theta_{t-1}$ 乘积形式，以便权重收缩幅度随余弦退火学习率同步平滑收尾。

![耦合正则项混入二阶矩被自适应分母稀释的缺陷对比 AdamW 解耦权重衰减路径，以及混合精度训练单参数 16 字节静态显存分布。](fig/adamw_decoupled.svg){width=92%}

系统层面还必须核算混合精度 AdamW 的静态显存硬账（见上图右侧）。前向权重与反向梯度虽采用脑浮点 16 位格式（brain floating point 16-bit，简称 BF16，含 7 位尾数，占 2 B）或半精度浮点（half-precision floating point，简称 FP16，占 2 B）以发挥张量核心高吞吐，优化器状态却绝不能降为 16 位。BF16 仅有 7 位尾数，相对分辨率约为 $2^{-7} \approx 7.8 \times 10^{-3}$；训练中后期单步更新量 $|\Delta \theta|$ 常仅为权重 $|\theta|$ 的 $10^{-4}$，直接在 BF16 上相加会在浮点对阶右移时被彻底舍入归零。工程上必须在高带宽显存中常驻三份单精度浮点（single-precision floating point，简称 FP32，含 23 位尾数，占 4 B）张量，即 FP32 主权重副本、一阶动量 $m$ 与二阶矩 $v$。参数量为 $\Psi$ 的模型仅静态常驻状态每参数便固定消耗 16 B 显存，明细如下表所示。

| 静态常驻显存分项 | 数值精度格式 | 单参数字节数 | 70 亿参数总显存 | 训练与推理生命周期职责 |
|---|---|---|---|---|
| 前向计算权重 | BF16 或 FP16 | 2 B | 14 GB | 前反向矩阵乘读取，在线推理部署仅需此项 |
| 反向传播梯度 | BF16 或 FP16 | 2 B | 14 GB | 反向逐层产出，跨卡全局归约后送入优化器 |
| 单精度主权重副本 | FP32 | 4 B | 28 GB | 精确累加 $10^{-4}$ 微小相对步进，防半精度对阶舍入归零 |
| 一阶动量状态 $m$ | FP32 | 4 B | 28 GB | 维护历史纯损失梯度指数滑动均值以提供阻尼 |
| 二阶矩状态 $v$ | FP32 | 4 B | 28 GB | 维护历史梯度平方均值以逐坐标自适应缩放步长 |
| 混合精度静态合计 | BF16 加 FP32 | 16 B | 112 GB | 主权重与 $m, v$ 三项优化器状态占 12 B（达总量 75%） |

同一个 70 亿参数模型半精度推理仅需 14 GB，开启 AdamW 训练仅静态常驻状态即增至 8 倍达 112 GB，其中 84 GB 优化器状态直接超出单张 80 GB H100 加速卡的物理容量上限。按屋顶线模型核算，每步更新需读入半精度梯度（2 B）与单精度主权重、$m$、$v$（12 B），算完再写回更新后的单精度三状态与下转型半精度权重（14 B），每参数产生 28 B 显存流量却仅执行十余次标量算术，算术强度不足 1 FLOP/Byte，属于极端访存带宽受限算子。单卡层面的单核融合优化器（fused AdamW，合并五组张量读写为一次片上寄存器扫描）与多卡层面的零冗余优化器（zero redundancy optimizer，简称 ZeRO，将 12 B 状态均摊切分至各数据并行卡，8 卡分片后单卡静态显存即从 112 GB 降至 $28 + 84 / 8 = 38.5$ GB）正是直接围绕这张账本构建的核心系统优化。在单机微调等显存受限场景下，工程上还可进一步采用分块动态 8 位量化（8-bit AdamW，按小块独立记录缩放因子将 $m, v$ 压缩至各占 1 B）或低秩分解二阶矩（如 Adafactor 仅存矩阵行列均值将二阶矩从 $O(mn)$ 压至 $O(m + n)$），在不损伤主权重累加精度的前提下大幅削减状态占用。

## 二阶曲率预条件与牛顿-舒尔茨矩阵正交化

动量法与 AdamW 均将二维层权重矩阵 $W \in \mathbb{R}^{m \times n}$ 拍平为一维孤立标量做轴对齐缩放；面对层内不同通道高度相关造成的斜向旋转峡谷时，纯对角预条件无法解开跨行列曲率耦合。经典牛顿法 $\theta_t = \theta_{t-1} - \eta H_t^{-1} g_t$ 与甘利俊一提出的自然梯度法 $\theta_t = \theta_{t-1} - \eta F_t^{-1} g_t$（采用度量预测分布库尔贝克-莱布勒散度 Kullback-Leibler divergence 简称 KL 散度曲率的费舍尔信息矩阵 Fisher information matrix $F_t = \mathbb{E}[\nabla \log p_\theta \nabla \log p_\theta^\top]$）虽能将椭圆等高线白化为正球面，却受制于 $O(N^2)$ 存储墙。现代结构化优化器在范数约束最速下降 $\Delta \theta^* = \arg\min_{\|\Delta \theta\| \le \eta} \langle g_t, \Delta \theta \rangle$ 框架下开辟了两条矩阵级路线（欧氏二范数导出普通负梯度，无穷范数导出稳态 Adam 对应的逐坐标符号下降 $-\eta \operatorname{sign}(g_t)$）。

第一条路线是双侧矩阵因子预条件，代表为克罗内克积近似曲率（Kronecker-factored approximate curvature，简称 K-FAC，Martens 与 Grosse 于 2015 年提出）与预条件随机张量优化（Shampoo，Gupta 等人于 2018 年提出）。利用线性层 $y = W x$ 单样本梯度 $G = g_y x^\top$ 的秩一外积结构，借克罗内克积（Kronecker product，$\otimes$）无需实例化 $(mn) \times (mn)$ 全矩阵，仅维护 $m \times m$ 左行统计矩阵 $L_t$（累积 $G_t G_t^\top$）与 $n \times n$ 右列统计矩阵 $R_t$（累积 $G_t^\top G_t$），双侧夹乘更新 $W_t = W_{t-1} - \eta L_t^{-1/4} G_t R_t^{-1/4}$（后续 SOAP 证明在 $L_t, R_t$ 特征基上运行 Adam 与之等价）。存储虽降至 $O(m^2 + n^2)$，但周期性求取矩阵负四分之一次幂仍需 FP32 特征分解与跨卡同步。

![展平对角缩放、双侧克罗内克积矩阵预条件与 Muon 五次牛顿-舒尔茨无求逆正交化谱白化的几何与奇异值演化对比。](fig/matrix_muon.svg){width=92%}

第二条高度适配张量核心硬件的前沿路线，是在矩阵谱范数（spectral norm，即最大奇异值 $\|\Delta W\|_{\text{op}} = \sigma_{\max}(\Delta W)$）约束下求最速下降，代表为牛顿-舒尔茨正交化动量优化器（momentum orthogonalized by Newton-Schulz，简称 Muon）[^613-muon-2024]。因层输出变化满足 $\|\Delta W x\|_2 \le \|\Delta W\|_{\text{op}} \|x\|_2$，约束谱范数恰能直接限定每层激活表示的单步最大偏移。设动量矩阵奇异值分解（singular value decomposition，简称 SVD）为 $M_t = U \Sigma V^\top$，谱范数球内的最速下降解析解正是丢弃奇异值幅值 $\Sigma$ 的极分解半正交因子

$$\Delta W^* = - \eta \, U V^\top = - \eta \, \operatorname{Ortho}(M_t)$$

神经网络梯度矩阵普遍呈低有效秩，少数大奇异值占据主要能量；映射 $U \Sigma V^\top \mapsto U V^\top$ 将全部非零奇异值统一拉平为 1（谱白化），大幅提速低奇异值稀有特征子空间的学习。为避开不支持半精度张量核心的精确 SVD，Muon 先按弗罗贝尼乌斯范数归一化 $X_0 = M_t / (\|M_t\|_F + \epsilon)$ 使奇异值落入 $(0, 1]$，再执行 5 步无求逆五次牛顿-舒尔茨多项式迭代（Newton-Schulz iteration）

$$X_{k + 1} = a X_k + b (X_k X_k^\top) X_k + c (X_k X_k^\top)^2 X_k$$

该递推保持奇异向量 $U, V$ 不变，等价于对各奇异值复合多项式 $a \sigma + b \sigma^3 + c \sigma^5$；取调优系数 $(3.4445, -4.7750, 2.0315)$ 仅需 5 步纯 BF16 矩阵乘即可把分化奇异值推至 1 附近，额外算力不足总训练量的 1% 且省去每参数 4 B 的二阶矩 $v$。`newton_schulz_orthogonalize` 的完整实现如下。

```python
def newton_schulz_orthogonalize(G, steps=5, coeffs=(3.4445, -4.7750, 2.0315), eps=1e-7):
    """利用五次牛顿—舒尔茨无求逆多项式迭代将二维动量矩阵逼近正交白化矩阵。"""
    a, b, c = coeffs
    tall = len(G) > len(G[0])
    X = mat_transpose(G) if tall else [row[:] for row in G]
    norm = math.sqrt(sum(v * v for row in X for v in row)) + eps
    X = [[v / norm for v in row] for row in X]
    for _ in range(steps):
        A = mat_mul(X, mat_transpose(X))
        A2 = mat_mul(A, A)
        B = [[b * A[i][j] + c * A2[i][j] for j in range(len(A))] for i in range(len(A))]
        BX = mat_mul(B, X)
        X = [[a * X[i][j] + BX[i][j] for j in range(len(X[0]))] for i in range(len(X))]
    return mat_transpose(X) if tall else X
```

当行数大于列数时，代码先转置以取较短边构造 $A = X X^\top$。以典型 70 亿参数模型中形状为 $4096 \times 14336$ 的前馈网络投影矩阵为例，单步正交化仅需在较短维度 $4096 \times 4096$ 方阵上执行十余次半精度通用矩阵乘；当全局批大小达数百万词元时，前反向传播的计算量正比于词元总数与矩阵元素数的乘积，而参数正交化开销与批大小无关，因此分摊后额外算力占比微乎其微。奇异值相差 100 倍（$10.0$ 至 $0.1$）的 $4 \times 4$ 旋转矩阵经 5 步迭代后，四列范数即收拢至 $0.713$ 到 $0.742$ 之间，最大非对角内积降至 $0.0465$。大模型落地时还需乘形状校准因子 $\sqrt{\max(m, n)}$（与按层权重范数校准步长的 LARS 及 LAMB 思想一脉相承，确保跨宽度单层输出均方根更新幅度一致）并配解耦权重衰减，且严格按几何分工，Muon 专管隐藏层稠密二维线性权重，按行独立索引的词嵌入表、分类头及一维归一化参数仍交由 AdamW 更新。

[^613-muon-2024]: 谱范数对偶最速下降由 Jeremy Bernstein 与 Laker Newhouse 系统阐明，Keller Jordan 等人于 2024 年提出五次牛顿-舒尔茨迭代 Muon 优化器，并在 Moonlight 等百亿级大模型预训练中得到规模化验证。

## 随机批量折中、预热退火日程与最大更新参数化

扩展至分布式数据并行集群时，首先需确定全局批大小（global batch size，$B$，单步更新汇总的样本或词元总数）的有效边界。设单样本梯度独立同分布，期望为真实梯度 $g$，单样本协方差为 $\Sigma$，则 $B$ 样本均值梯度 $\hat{g}_B$ 满足

$$\mathbb{E}[\hat{g}_B] = g, \qquad \operatorname{Cov}(\hat{g}_B) = \frac{1}{B} \Sigma$$

单样本更新（$B = 1$）噪声方差 $\operatorname{tr}(\Sigma)$ 极大，且前反向退化为低算术强度的矩阵乘向量算子，无法发挥张量核心吞吐；适中小批量既按 $1 / B$ 压低方差又拼成高吞吐稠密矩阵乘；但盲目扩至超大批量或全批量则会撞上统计饱和墙。McCandlish 等人于 2018 年以噪声与信号能量比定义梯度噪声尺度 $\mathcal{B}_{\text{noise}} = \operatorname{tr}(\Sigma) / \|g\|_2^2$（曲率加权形式为 $\operatorname{tr}(H \Sigma) / (g^\top H g)$），直接给出临界批大小（critical batch size，$B_{\text{crit}} \approx \mathcal{B}_{\text{noise}}$）。收敛所需更新步数 $S(B)$ 与总样本算力 $E(B) = B \cdot S(B)$ 服从双曲折中律

$$\frac{S(B)}{S_{\min}} \approx 1 + \frac{B_{\text{crit}}}{B}, \qquad \frac{E(B)}{E_{\min}} \approx 1 + \frac{B}{B_{\text{crit}}}$$

![单样本、适中小批量与超临界大批量的梯度方差及硬件矩阵吞吐折中，以及临界批大小界定的数据并行收敛步数边界。](fig/batch_noise_tradeoff.svg){width=92%}

当 $B \ll B_{\text{crit}}$ 时，批大小翻倍使方差减半，允许调大步长令步数 $S(B)$ 近似减半而总样本算力 $E(B) \approx E_{\min}$ 基本不变，扩卡可近似线性缩短训练时间；一旦 $B \gg B_{\text{crit}}$，随机噪声已被滤除，步长受确定性最大曲率 $2 / \lambda_{\max}$ 限制，继续扩批无法再减步数（$S(B) \to S_{\min}$），只会令总算力开销成倍增加；恰好取 $B = B_{\text{crit}}$ 时，系统以约两倍最小步数与两倍最小样本算力达成训练耗时与算力成本的均衡。在现代大语言模型预训练早期，随机权重远离极小点、真实梯度范数 $\|g\|_2$ 较大，临界批量往往仅为数十万词元；随着损失下降、$\|g\|_2$ 显著缩小，分母变小推动 $B_{\text{crit}}$ 在中后期持续攀升至数百万乃至上千万词元。工业界据此广泛采用批大小渐进放大（batch size rampup）策略，起步阶段以较小批量高频更新跨过陡坡，中后期分阶段成倍调大全局批量以吸纳数千张加速卡的数据并行吞吐。在 $B \le B_{\text{crit}}$ 内将批量放大 $k$ 倍时，SGD 与动量法适用线性缩放 $\eta(k B_0) = k \eta(B_0)$，而更新已被 $\sqrt{\hat{v}_t}$ 归一化的 AdamW 则按独立噪声叠加标准差采用平方根缩放 $\eta(k B_0) = \sqrt{k} \, \eta(B_0)$ 更为稳健。

时间维上，现代训练普遍采用线性预热（linear warmup，起始若干步将学习率从零线性升至峰值的启动缓冲期）衔接余弦退火（cosine annealing，按余弦半周期光滑曲线从峰值平滑衰减至末期底值的收敛日程），并配全局梯度范数裁剪（global gradient norm clipping，在梯度流入优化器前对超阈值梯度向量做保向等比例缩小的防爆护栏），三者在完整训练周期中的协同作用如下图所示。

![线性预热抑制初期二阶矩低样本失真并衔接余弦退火的学习率日程曲线，以及全局梯度二范数裁剪拦截突发损失尖峰的几何机制。](fig/warmup_cosine_clip.svg){width=92%}

训练刚启动时权重处于陡峭随机区，且 AdamW 二阶矩 $\hat{v}_t$ 仅累积了寥寥数批样本、统计方差极大，前 $T_{\text{warm}}$ 步线性预热可防止偶发极小分母制造失控巨步，让二阶矩先在安全小步下沉淀出可靠的局部曲率尺度。越过峰值 $\eta_{\max}$ 后，余弦退火在总步数 $T_{\text{total}}$ 内平滑降至底值 $\eta_{\min}$（常取 $0.1 \eta_{\max}$）[^613-wsd-2024]；余弦曲线在峰值附近导数平缓，留出充裕的高学习率窗口跨越局部鞍点并探索宽阔盆地，而在临近训练终点时斜率再次趋缓，逐步压低正比于 $\eta_t$ 的小批量随机稳态振荡半径，令参数平稳沉降到平坦极小值底部

$$\eta_t = \eta_{\min} + \frac{1}{2} (\eta_{\max} - \eta_{\min}) \left(1 + \cos\!\left(\pi \frac{t - T_{\text{warm}}}{T_{\text{total}} - T_{\text{warm}}}\right)\right), \qquad T_{\text{warm}} < t \le T_{\text{total}}$$

`warmup_cosine_lr` 函数的实现如下。

```python
def warmup_cosine_lr(step, total_steps, lr_max, lr_min, warmup_steps):
    """计算线性预热衔接余弦退火在第 step 步（从 1 开始计数）的当前学习率。"""
    if step <= warmup_steps:
        return lr_max * (step / max(1, warmup_steps))
    if step >= total_steps:
        return lr_min
    progress = (step - warmup_steps) / max(1, total_steps - warmup_steps)
    cosine = 0.5 * (1.0 + math.cos(math.pi * progress))
    return lr_min + (lr_max - lr_min) * cosine
```

为防御预训练途中脏数据批诱发的突发损失尖峰（loss spike），工程上常将 $\beta_2$ 从经典的 $0.999$（1000 步长记忆窗口）调低至 $0.95$（约 20 步窗口以快速遗忘异常平方值），并在梯度流入 AdamW 前按阈值 $c$（常取 $1.0$）执行全局裁剪 $g_t \leftarrow g_t \cdot \min(1, c / \|g_t\|_2)$，在保留全网梯度下降方向的同时阻断极端梯度污染历史矩状态。

[^613-wsd-2024]: 在总词元预算未预先固定的持续预训练中，近年还广泛采用预热-稳定-衰减（WSD）日程，主干阶段维持恒定高学习率以便随时从任意检查点拉出分支快速退火收尾。

空间宽度扩展上，百亿级大模型无法直接在全尺寸上做网格搜参，需先在窄代理模型（如基准宽度 $d_0 = 256$）上搜出最优基础学习率 $\eta_{\text{base}}^*$，再迁移至宽大模型（如目标宽度 $d = 4096$，放大倍数 $m = d / d_0 = 16$）。在标准参数化（standard parameterization，简称 SP，全网各层共用与宽度无关的同一学习率）下，模型加宽会导致最优学习率大幅左移。Yang 等人提出的最大更新参数化（maximal update parameterization，简称 $\mu\text{P}$，按层拓扑角色随宽度缩放初始化与学习率以维持每层激活及单步增量恒为 $\Theta(1)$ 的参数化规则）指明了代数根源。初始化时随机权重 $W_{\ell, 0}$ 与输入激活 $h_{\ell-1}$ 统计独立，$d$ 项内积按中心极限定理随 $\sqrt{d}$ 增长，故标准差取 $1 / \sqrt{d}$ 即可稳定初始激活；但经 AdamW 更新后，权重增量 $\Delta W_\ell$ 由输入激活外积生成，与 $h_{\ell-1}$ 高度相干共线，$d$ 项同号内积 $\Delta W_\ell h_{\ell-1}$ 改为按大数定律随宽度线性增长为 $\Theta(d \cdot \eta_{\text{hidden}})$。因此隐藏层与末端分类读出层的 AdamW 学习率必须按 $1 / m$ 反比缩小，而仅做单行查表、无内积求和的输入词嵌入层学习率则保持 $\eta_{\text{base}}$ 不变（自注意力点积缩放亦同步改为 $1 / d_{\text{head}}$），汇总如下表所示。

| 网络参数层拓扑角色 | SP 初始化标准差 | SP 下 AdamW 学习率与后果 | $\mu\text{P}$ 初始化标准差（$m = d / d_0$） | $\mu\text{P}$ 下 AdamW 单层学习率 |
|---|---|---|---|---|
| 输入词嵌入层（$V \to d$） | $\sigma_0$ | $\eta_{\text{base}}$（单行查表，正常） | $\sigma_0$ | $\eta_{\text{base}}$（无内积求和，保持不变） |
| 隐藏线性层（$d \to d$） | $\sigma_0 / \sqrt{m}$ | $\eta_{\text{base}}$（激活增量按 $m$ 倍发散） | $\sigma_0 / \sqrt{m}$ | $\eta_{\text{base}} / m$（抵消 $d$ 项相干内积放大） |
| 输出读出层（$d \to V$） | $\sigma_0 / \sqrt{m}$ | $\eta_{\text{base}}$（对数几率随宽度发散） | $\sigma_0 / m$（或输出乘 $1 / m$） | $\eta_{\text{base}} / m$（保持对数几率增量为 $\Theta(1)$） |

按上表缩放后，若在宽度 $d_0 = 256$ 的窄代理模型上搜得 $\eta_{\text{base}}^* = 1.6 \times 10^{-3}$，零样本迁移至宽度 $d = 4096$（$m = 16$）的 70 亿参数模型时，词嵌入层保持 $1.6 \times 10^{-3}$ 不变，隐藏线性层与读出层则精确折算为 $1.6 \times 10^{-3} / 16 = 1.0 \times 10^{-4}$。`mup_layer_lrs_and_memory` 浓缩了该按层折算与分片显存核算逻辑。

```python
def mup_layer_lrs_and_memory(base_lr, base_width, target_width, num_params, zero_shards=1):
    """按最大更新参数化缩放各层学习率，并核算混合精度 AdamW 单卡静态显存字节数。"""
    width_ratio = base_width / target_width
    lrs = {
        "embed": base_lr,
        "hidden": base_lr * width_ratio,
        "readout": base_lr * width_ratio,
    }
    param_and_grad_bytes = 4 * num_params
    optim_state_bytes = (12 * num_params) // zero_shards
    return lrs, param_and_grad_bytes + optim_state_bytes
```

工业界评测新型优化器时须恪守公平算力基准准则（如 AlgoPerf 规范），即为参评各方独立扫描学习率与衰减超参数以比较最优调优包络线，以计入预条件与通信开销的真实挂钟时间和总浮点算力为标尺，并在跨越数量级的模型规模上检验缩放幂律收益。至此，从多层非线性前向表示、自动微分反向求导到高维病态曲面上的优化器更新，通用深度学习的三块算法基石已完整闭合，后续小节将进一步把局部卷积平移不变性、自回归因果注意力与图拓扑偏置注入网络结构，展开面向视觉、序列与图数据的领域架构演进。

## 参考来源

| 来源文献与报告 | 作者与年份 | 核心贡献与对应知识点 |
|---|---|---|
| Some Methods of Speeding Up the Convergence of Iteration Methods (*USSR Computational Mathematics and Mathematical Physics*) | Boris T. Polyak（1964） | 提出重球经典动量法，证明指数滑动平均在病态曲率下将收敛步数从 $O(\kappa)$ 压缩至 $O(\sqrt{\kappa})$ |
| A Method for Solving the Convex Programming Problem with Convergence Rate $O(1/k^2)$ (*Soviet Mathematics Doklady*) | Yurii Nesterov（1983） | 提出涅斯捷罗夫前瞻加速梯度（NAG），通过在惯性落点求梯度抑制谷底过冲 |
| Adaptive Subgradient Methods for Online Learning (*JMLR*)；Neural Networks for Machine Learning Lecture 6e | John Duchi 等（2011）；Geoffrey Hinton（2012） | 分别提出历史梯度平方累加的 AdaGrad 与指数滑动窗口的 RMSProp |
| Adam, A Method for Stochastic Optimization (*ICLR*) | Diederik P. Kingma, Jimmy Ba（2015） | 融合一阶动量与二阶原始矩估计，推导并引入初期零偏置校正公式 |
| Decoupled Weight Decay Regularization (*ICLR*) | Ilya Loshchilov, Frank Hutter（2019） | 揭示自适应分母稀释耦合 $L_2$ 正则的缺陷，提出解耦权重衰减优化器 AdamW 与余弦退火日程 |
| Optimizing Neural Networks with Kronecker-factored Approximate Curvature (*ICML*)；Shampoo (*ICML*) | James Martens, Roger Grosse（2015）；Vineet Gupta 等（2018） | 利用双侧小矩阵克罗内克积近似高维层曲率，开启结构化张量预条件路线 |
| Old Optimizer, New Norm (*arXiv 2409.20325*)；Muon；Muon is Scalable for LLM Training (*arXiv 2502.16982*) | Jeremy Bernstein, Laker Newhouse（2024）；Keller Jordan 等（2024）；Jingyuan Liu 等（2025） | 建立谱范数最速下降框架，设计五次牛顿-舒尔茨无求逆正交化优化器 Muon 并验证大模型扩展性 |
| An Empirical Model of Large-Batch Training (*arXiv 1812.06162*) | Sam McCandlish, Jared Kaplan, Dario Amodei 等（2018） | 提出梯度噪声尺度与临界批大小双曲折中模型，界定分布式数据并行有效扩批边界 |
| Tensor Programs V, Tuning Large Neural Networks via Zero-Shot Hyperparameter Transfer (*arXiv 2203.03466*) | Greg Yang, Edward J. Hu 等（2022） | 提出最大更新参数化（$\mu\text{P}$），按层角色缩放学习率实现窄代理模型向大模型的零样本超参数迁移 |
