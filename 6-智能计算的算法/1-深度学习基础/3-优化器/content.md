# 优化器

在 6.1.1 与 6.1.2 中，我们已经建立起神经网络训练的前半条闭环，前向传播逐层算出预测值与标量损失 $L(\theta)$，反向传播逆向运用链式法则，以约两倍于前向的浮点运算量求出损失对全部参数 $\theta \in \mathbb{R}^N$ 的梯度向量 $g_t = \nabla_\theta L(\theta_{t-1})$。然而，梯度仅给出当前点附近损失上升最快的局部线性方向，至于参数沿何种方向迈出多大步幅、如何抑制小批量随机噪声、如何化解不同维度间悬殊的曲率差异，则全部由优化器（optimizer）决定。现代大模型参数动辄数十亿至上万亿，损失曲面遍布狭长峡谷与鞍点，直接套用朴素随机梯度下降极易陷入陡向震荡、缓向爬行的僵局，甚至在混合精度运算与大规模数据并行下遭遇数值失稳与显存溢出。

本小节统一记第 $t$ 步（$t \ge 1$）的参数为 $\theta_t$，小批量样本数为 $B$，随机梯度为 $g_t$，基础学习率为 $\eta$；提及“设备显存”时指图形处理器或专用 AI 加速器的高带宽显存，“CPU 主机”指负责调度训练循环的处理器节点。全节按“一阶自适应与显存账本—二阶预条件与矩阵白化—并行批大小与跨规模迁移”三步递进，逻辑结构如下图所示。

![本小节的逻辑结构导图。从高维病态曲率与随机梯度噪声的双重挑战出发，依次剖析动量与自适应学习率优化器、二阶预条件与矩阵结构化优化器，以及临界批大小缩放与最大更新参数化跨规模迁移。](fig/roadmap.svg){width=95%}

全节第一部分将剖析高维病态曲率下朴素随机梯度下降的收敛瓶颈，用海森矩阵条件数揭示陡轴稳定性如何制约缓轴速度；随后推导经典动量法与涅斯捷罗夫加速梯度的滑动平均阻尼机理，梳理 AdaGrad、RMSProp 到 Adam 的自适应步长演进与初期零偏置校正，并重点辨析耦合 $L_2$ 正则与解耦权重衰减 AdamW 的代数差异，算清混合精度下每参数 $16$ 字节的静态显存账本。

看清逐元素标量缩放忽略层内交叉耦合的局限后，第二部分将把视角从一维向量升维至二维矩阵空间。该部分将阐明牛顿法与自然梯度法曲率白化的理想性质及 $O(N^2)$ 存储、$O(N^3)$ 求逆墙，介绍用双侧小矩阵克罗内克积近似全曲率的 K-FAC 与 Shampoo，并聚焦基于五次牛顿—舒尔茨无求逆多项式迭代对二维权重动量做正交化谱白化的 Muon 优化器。

掌握更新方向与预条件后，第三部分将转向分布式训练的宏观超参数规律。该部分将推导小批量梯度方差衰减与临界批大小边界，对比扩批时的线性与平方根学习率缩放法则，讲解线性预热与余弦退火调度，阐明最大更新参数化（$\mu\text{P}$）如何按层宽度缩放学习率以实现窄模型向百倍大模型的零样本超参数迁移，并归纳固定算力下的优化器评测准则。

读完本小节，读者应当能够用海森条件数解释狭长峡谷横向震荡的原因，说明动量阻尼与 Adam 零偏置校正机理；能够从更新式上证明耦合 $L_2$ 正则与解耦 AdamW 的不等价性，并核算混合精度 AdamW 单参数 $16$ 字节显存账本；能够阐述从对角缩放、克罗内克积预条件到牛顿—舒尔茨正交化（Muon）的谱白化思想；能够依据梯度噪声尺度解释临界批大小上限，并运用预热余弦退火与 $\mu\text{P}$ 规则指导跨规模调参（正文末尾附有简明参考解答，供学完对照自检）。

## 病态曲率峡谷与动量阻尼加速

在局部极小点 $\theta^*$（满足 $\nabla L(\theta^*) = 0$）邻域内对损失 $L(\theta)$ 做二阶泰勒展开，损失曲面由对称半正定的海森矩阵（Hessian matrix，$H = \nabla^2 L(\theta^*) \in \mathbb{R}^{N \times N}$）近似刻画为二次型

$$L(\theta) \approx L(\theta^*) + \frac{1}{2} (\theta - \theta^*)^\top H (\theta - \theta^*)$$

对海森矩阵做正交特征分解 $H = Q \Lambda Q^\top$，设特征值满足 $0 < \lambda_{\min} = \lambda_1 \le \cdots \le \lambda_N = \lambda_{\max}$，每个特征值 $\lambda_i$ 度量损失沿对应主轴弯曲的陡峭程度。执行朴素梯度下降 $\theta_t = \theta_{t-1} - \eta \nabla L(\theta_{t-1})$ 并投影至特征坐标 $z_t = Q^\top (\theta_t - \theta^*)$，各主轴误差按几何级数独立演化为

$$z_{t, i} = (1 - \eta \lambda_i) z_{t - 1, i} = (1 - \eta \lambda_i)^t z_{0, i}$$

要令所有主轴均收敛，必须满足 $|1 - \eta \lambda_i| < 1$，最陡峭的最大特征值轴直接卡死了全局学习率上限 $\eta < 2 / \lambda_{\max}$。当不同方向曲率悬殊，即海森矩阵条件数（condition number）$\kappa = \lambda_{\max} / \lambda_{\min} \gg 1$ 时，即便取理论最优步长 $\eta^* = 2 / (\lambda_{\max} + \lambda_{\min})$，最平缓主轴每步的误差收缩因子也仅为

$$1 - \eta^* \lambda_{\min} = \frac{\kappa - 1}{\kappa + 1} \approx 1 - \frac{2}{\kappa}$$

这意味着为防最陡谷壁飞出发散，全局步长被迫压得极小；参数在陡轴上来回跨谷锯齿弹跳（$1 - \eta \lambda_{\max}$ 接近 $-1$，相邻两步误差不断改变正负号），而在通往极小点的平缓谷底轴上每步仅缩减约 $2 / \kappa$，收敛步数随条件数呈 $O(\kappa)$ 线性恶化。以条件数 $\kappa = 100$ 的二维二次峡谷 $f(x, y) = 0.5 x^2 + 50 y^2$（平缓轴曲率 $\lambda_1 = 1$，陡峭轴曲率 $\lambda_2 = 100$）为例，稳定步长必须严格小于 $2 / 100 = 0.02$；若取 $\eta = 0.018$，陡峭轴每步乘以 $1 - 1.8 = -0.8$ 在谷壁两侧剧烈折返，平缓轴每步却只乘以 $1 - 0.018 = 0.982$，连续走完 $100$ 步仍残留约 $16\%$ 的初始距离。在多层神经网络中，层间权重雅可比矩阵的连乘效应与输入特征的词频跨度极易制造出条件数超过 $10^4$ 的狭长病态峡谷（ill-conditioned canyon）。

既然陡轴梯度每步正负翻转、缓轴梯度持续同向，模拟物理学中有阻尼重球在谷坡滚动的惯性直觉便给出了破局之道。波利亚克（Boris Polyak）于 1964 年提出的经典动量法（classical momentum，又称重球法 heavy-ball method）为每个参数引入速度状态向量 $m_t \in \mathbb{R}^N$（初始化 $m_0 = 0$），以衰减系数 $\beta_1 \in [0, 1)$（工程中常取 $0.9$）对历史梯度做指数滑动平均（exponential moving average，简称 EMA）

$$m_t = \beta_1 m_{t - 1} + g_t, \qquad \theta_t = \theta_{t - 1} - \eta m_t$$

展开式 $m_t = \sum_{k=0}^{t-1} \beta_1^k g_{t-k}$ 兼具横向阻尼与纵向加速双重收益。在跨谷震荡的陡峭方向上，相邻步梯度正负相反，加权求和时彼此抵消，抑制了高频横向摆动；在方向恒定的平缓谷底轴上，稳态梯度则按等比级数累加放大至 $\sum_{k=0}^{\infty} \beta_1^k = 1 / (1 - \beta_1)$ 倍（当 $\beta_1 = 0.9$ 时等效推进速度提升 $10$ 倍），在确定性二次曲面上可将最优收敛步数从 $O(\kappa)$ 显著压缩至 $O(\sqrt{\kappa})$。

尤里·涅斯捷罗夫（Yurii Nesterov）于 1983 年进一步提出涅斯捷罗夫加速梯度（Nesterov accelerated gradient，简称 NAG）[^nesterov-note]。经典动量在当前点 $\theta_{t-1}$ 求梯度后再叠加历史惯性步 $-\eta \beta_1 m_{t-1}$，当重球高速冲向谷底对面陡坡时，当前点梯度尚未感知前方即将上坡，容易产生过冲；相比之下，NAG 既然明知本步至少会沿历史惯性滑行至前瞻点 $\tilde{\theta}_{t-1} = \theta_{t-1} - \eta \beta_1 m_{t-1}$，便先迈出这一步，直接在前瞻位置求梯度纠偏

$$m_t = \beta_1 m_{t - 1} + \nabla L(\theta_{t - 1} - \eta \beta_1 m_{t - 1}), \qquad \theta_t = \theta_{t - 1} - \eta m_t$$

该超前制动机制在接近谷底曲率急变区时能够提前减速（需留意前瞻步也会收紧最大特征值轴的稳定步长上限至 $\eta \lambda_{\max} < \frac{2 + 2\beta_1}{1 + 2\beta_1}$，调参时步长不宜直接照搬无动量极限）。三类一阶优化器在条件数 $\kappa = 100$ 峡谷上的轨迹对照如下图所示。

[^nesterov-note]: 实际框架为省去前瞻权重副本，通常经变量代换将 NAG 等价改写为在当前点求一次梯度 $g_t$ 后以 $\beta_1 m_t + g_t$ 更新参数，其前瞻阻尼数学本质与原式完全一致。

![狭长病态二次峡谷（$f(x, y) = 0.5 x^2 + 50 y^2$，海森条件数 $\kappa = 100$）上的三类一阶优化轨迹对比。朴素 SGD 受限于陡轴稳定步长而在谷壁间剧烈锯齿弹跳；动量法通过指数滑动平均抵消横向震荡并沿谷底加速；Adam 利用逐坐标二阶矩均方根重缩放直接抹平两轴曲率差异。](fig/canyon_trajectories.svg){width=95%}

配套仓库 `code/optimizers.py`（测试见 `code/test.py`）用纯 Python 标准库在 $f(x, y) = 0.5 x^2 + 50 y^2$ 上实现了上述优化器的同起点教学示意对比（真实框架在设备显存上以融合向量核函数执行），代码如下。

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

从 $(10, 1)$（初始损失 $100$）迭代 $160$ 步，朴素 SGD 取近临界步长 $\eta = 0.018$ 后残余损失仍达 $0.150$；而经典动量与 NAG 在 $\eta = 0.012, \beta_1 = 0.82$ 下已将损失分别压至 $7.32 \times 10^{-13}$ 与 $6.12 \times 10^{-13}$。

## 自适应学习率演进与 Adam 偏置校正

动量法仍令全网共享单一标量学习率 $\eta$。然而在含离散词嵌入表与深层残差结构的网络中，高频词与低频词、浅层与深层之间的梯度幅值常相差数十至上千倍，单一学习率无法兼顾大梯度维度的稳定与稀疏维度的推进。自适应学习率（adaptive learning rate）家族通过为每个参数统计历史梯度平方并除以均方根来逐坐标调节步幅，经历了三代演进。

第一代 AdaGrad（Duchi 等，2011 年）累加从第 $1$ 步至今的全部梯度平方 $r_{t, i} = r_{t-1, i} + g_{t, i}^2$ 并按 $\eta / (\sqrt{r_{t, i}} + \epsilon)$ 缩放步长；但在数十万步非凸深度学习训练中，单调递增的 $r_{t, i}$ 会令有效学习率过早衰减停滞。第二代均方根传播（root mean square propagation，简称 RMSProp，杰弗里·辛顿 2012 年提出）将无界累加改为遗忘因子 $\beta_2 \in [0, 1)$ 的指数滑动平均

$$v_t = \beta_2 v_{t - 1} + (1 - \beta_2) g_t \odot g_t, \qquad \theta_t = \theta_{t - 1} - \frac{\eta}{\sqrt{v_t} + \epsilon} \odot g_t$$

其中 $\odot$ 为逐元素乘积。$v_t$ 仅统计最近约 $1 / (1 - \beta_2)$ 步窗口内的局部梯度二阶原始矩，在非平稳曲面上可持续动态调节步长。

第三代自适应矩估计（adaptive moment estimation，简称 Adam，Kingma 与 Ba 2015 年提出）融合了一阶动量 $m_t$ 与二阶矩 $v_t$，并引入关键的零偏置校正（bias correction）。从零初值 $m_0 = 0, v_0 = 0$ 递推

$$m_t = \beta_1 m_{t - 1} + (1 - \beta_1) g_t, \qquad v_t = \beta_2 v_{t - 1} + (1 - \beta_2) g_t \odot g_t$$

将 $v_t$ 展开为 $(1 - \beta_2) \sum_{k=1}^{t} \beta_2^{t-k} g_k \odot g_k$，在平稳二阶矩假设下取期望并代入等比求和，可得

$$\mathbb{E}[v_t] = \mathbb{E}[g \odot g] \cdot (1 - \beta_2) \sum_{k=1}^{t} \beta_2^{t - k} = (1 - \beta_2^t) \, \mathbb{E}[g \odot g]$$

一阶矩同理满足 $\mathbb{E}[m_t] = (1 - \beta_1^t) \mathbb{E}[g]$。在典型配置 $\beta_1 = 0.9, \beta_2 = 0.999$ 下，第 $1$ 步 $1 - \beta_2^1 = 0.001$，若直接用未校正的 $m_1 / \sqrt{v_1}$ 更新，实际步幅会被无端放大 $0.1 / \sqrt{0.001} \approx 3.16$ 倍而引发初期发散。Adam 显式除以 $(1 - \beta_1^t)$ 与 $(1 - \beta_2^t)$ 恢复无偏估计

$$\hat{m}_t = \frac{m_t}{1 - \beta_1^t}, \qquad \hat{v}_t = \frac{v_t}{1 - \beta_2^t}, \qquad \theta_t = \theta_{t - 1} - \eta \frac{\hat{m}_t}{\sqrt{\hat{v}_t} + \epsilon}$$

当某维度梯度稳定在常数 $c$ 时，$\hat{m}_t / \sqrt{\hat{v}_t} \approx \operatorname{sign}(c)$，无论该层原始梯度被网络深度放大百倍或缩小百倍，单步位移均被自动锚定在标量学习率 $\eta$ 附近；而在随机噪声剧烈波动的维度上，$|\hat{m}_t| \ll \sqrt{\hat{v}_t}$，梯度信噪比下降促使有效步幅自动收缩。分母中的极小正常数 $\epsilon$（单精度下常取 $10^{-8}$，混合精度下有时取 $10^{-6}$）既防止零梯度除零溢出，又限制了静默参数的最大步长放大倍数。

在实际大模型训练配方中，二阶矩衰减系数 $\beta_2$ 与全局梯度裁剪（gradient clipping）构成一对紧密协同的护栏。经典推荐值 $\beta_2 = 0.999$ 对应的有效历史记忆窗口约为 $1 / (1 - \beta_2) = 1000$ 步；当预训练途中遇到异常脏数据批引发突发性损失尖峰（loss spike）时，过长的记忆窗口会导致 $v_t$ 迟迟居高不下、压制后续上千步的正常学习，因此现代大语言模型预训练普遍将 $\beta_2$ 调低至 $0.95$（记忆窗口缩短为约 $20$ 步），并在梯度送入 Adam 更新器之前先按全局二范数上限 $c$（通常取 $1.0$）执行缩放裁剪 $g_t \leftarrow g_t \cdot \min(1, c / \|g_t\|_2)$，从源头拦截单步极端异常梯度污染优化器历史状态。

## 解耦权重衰减 AdamW 与优化器状态显存账本

早期视觉实验发现，带 $L_2$ 正则化的 Adam 泛化精度常逊于动量 SGD。Loshchilov 与 Hutter（2019 年）指出，根源在于自适应优化器下“$L_2$ 正则化”与“权重衰减（weight decay）”不再等价。在朴素 SGD 中，向损失添加 $\frac{\lambda}{2} \|\theta\|_2^2$ 使梯度变为 $\tilde{g}_t = \nabla L(\theta_{t-1}) + \lambda \theta_{t-1}$，更新式 $\theta_t = (1 - \eta \lambda) \theta_{t-1} - \eta \nabla L(\theta_{t-1})$ 确实等价于权重按统一比例衰减。然而若将 $\tilde{g}_t$ 送入 Adam，正则项不仅污染 $m_t, v_t$，更在更新时被一并除以自适应分母 $\sqrt{\hat{v}_t} + \epsilon$，实际衰减项扭曲为

$$\Delta \theta_{t, \text{decay}}^{(L_2)} \approx - \frac{\eta \lambda}{\sqrt{\hat{v}_t} + \epsilon} \odot \theta_{t - 1}$$

梯度历史幅值大的活跃参数拥有很大的 $\sqrt{\hat{v}_t}$，其有效衰减率反而被稀释得微乎其微；梯度稀疏的参数却遭受过猛抹零。解耦权重衰减（decoupled weight decay）优化器 AdamW 将权重衰减从梯度中剥离，仅用纯数据损失梯度 $g_t = \nabla L(\theta_{t-1})$ 统计 $m_t, v_t$，并在更新时绕开 $\sqrt{\hat{v}_t}$ 直接按比例收缩权重

$$\theta_t = (1 - \eta \lambda) \theta_{t - 1} - \eta \frac{\hat{m}_t}{\sqrt{\hat{v}_t} + \epsilon}$$

由此所有参数均享有恒定相对衰减率 $\eta \lambda$，学习率与衰减系数的超参数调优也得以解耦，使 AdamW 成为现代大模型预训练的默认一阶底座。在工程实践中配置参数组（parameter groups）时还须遵循一条重要细则，解耦权重衰减 $\lambda > 0$（大模型常取 $0.1$）仅施加在全连接层、卷积层与注意力投影层等二维及高维线性变换权重矩阵上；而对于层归一化（LayerNorm / RMSNorm）的一维缩放增益向量以及各层一维偏置向量，必须显式将其权重衰减设为 $\lambda = 0$，避免正则化无端压缩归一化层的特征输出方差与平移自由度。配套代码 `code/optimizers.py` 中的 `adam_vs_adamw_step` 定量对比了两条更新路径，如下所示。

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

取 $w = 2.0, \eta = 0.01, \lambda = 0.1$ 且令纯损失梯度为零，AdamW 在低二阶矩（$v = 10^{-4}$）与高二阶矩（$v = 100$）通道上的衰减量严格相等（均为 $0.002$），而耦合 $L_2$ 在高二阶矩通道上暴跌至 $6 \times 10^{-6}$。

![耦合 $L_2$ 正则对比解耦权重衰减 AdamW 的更新数据流，以及混合精度训练下每个参数 16 字节的静态显存账本。](fig/adamw_memory.svg){width=95%}

系统层面还须算清 AdamW 的显存硬账（上图右侧）。衔接 2.1.2 的浮点格式，混合精度训练虽用 16 位半精度（BF16 或 FP16，占 $2$ 字节）存放前向权重与反向梯度以跑满张量核心，但优化器状态绝不能直接降为 16 位。以仅有 $7$ 位尾数的 BF16（相对精度约 $7.8 \times 10^{-3}$）为例，训练中后期单步更新量 $\Delta \theta$ 常仅为权重 $\theta$ 的 $10^{-4}$，直接在 BF16 上相加会在对阶舍入时被彻底吞噬归零！因此工程上必须常驻 32 位单精度（FP32，各占 $4$ 字节）的主权重副本（master weights）、一阶动量 $m$ 与二阶矩 $v$。参数量为 $\Psi$ 的模型仅静态常驻状态每参数便消耗 $16$ 字节设备显存，明细如下表所示。

| 常驻显存分项 | 精度格式 | 单参数字节 | $70$ 亿（$7\text{B}$）总显存 | 系统生命周期与用途 |
|---|---|---|---|---|
| 前向计算权重 | BF16 / FP16 | $2\text{ B}$ | $14\text{ GB}$ | 前反向矩阵乘读取（部署推理仅需此项） |
| 反向传播梯度 | BF16 / FP16 | $2\text{ B}$ | $14\text{ GB}$ | 反向产出，跨卡归约后送入优化器 |
| 单精度主权重副本 | FP32 | $4\text{ B}$ | $28\text{ GB}$ | 防微小步进加到大权重上被尾数舍入归零 |
| 一阶动量状态 $m$ | FP32 | $4\text{ B}$ | $28\text{ GB}$ | 历史梯度指数滑动均值 |
| 二阶矩状态 $v$ | FP32 | $4\text{ B}$ | $28\text{ GB}$ | 历史梯度平方均值，自适应缩放步长 |
| **静态训练总计** | **混合精度** | **$16\text{ B}$** | **$112\text{ GB}$** | **主权重与 $m, v$ 三项独占 $75\%$（$12\text{ B}$）** |

同一个 $70$ 亿参数模型半精度推理仅需 $14\text{ GB}$，开启 AdamW 训练仅静态状态即暴涨八倍至 $112\text{ GB}$，其中单精度主权重、$m$ 与 $v$ 三项优化器状态（$12\text{ B}$/参数）独占 $84\text{ GB}$，直接撑爆单张 $80\text{ GB}$ H100 加速卡的物理容量上限！不仅在容量上占大头，从 5.2.3 的屋顶线（Roofline）模型审视，优化器步进每次需从高带宽显存读取半精度梯度（$2\text{ B}$）、单精度主权重与 $m, v$（共 $12\text{ B}$），算完再写回单精度主权重、$m, v$ 与下转型后的半精度前向权重（共 $14\text{ B}$），每个参数累计产生 $28$ 字节显存流量却仅执行十余次标量算术，算术强度不足 $1\text{ FLOP/Byte}$，属于极端访存带宽受限算子。因此，7.4.4 讨论的单核融合优化器核函数（fused AdamW，把五组张量读写合并为一次片上扫描）与 8.1.4 即将深入剖析的分布式零冗余优化器状态分片（ZeRO，将 $12\text{ B}$ 状态均摊至 $K$ 张数据并行卡，$8$ 卡分片后单卡静态显存即从 $112\text{ GB}$ 骤降至 $28 + 84 / 8 = 38.5\text{ GB}$）正是直接围绕这张账本展开的系统级核心优化。

## 二阶曲率预条件与现代矩阵正交化优化器

动量法与 AdamW 均将二维层权重矩阵 $W \in \mathbb{R}^{m \times n}$ 拍平为一维孤立标量，仅做轴对齐的对角缩放；面对多层神经元高度相关造成的斜向旋转峡谷时，纯对角预条件无法解开跨参数曲率耦合。理论上，经典牛顿法 $\theta_t = \theta_{t-1} - \eta H_t^{-1} g_t$ 与甘利俊一提出的自然梯度法 $\theta_t = \theta_{t-1} - \eta F_t^{-1} g_t$（采用度量输出分布库尔贝克—莱布勒散度曲率的费舍尔信息矩阵 Fisher information matrix $F_t = \mathbb{E}[\nabla \log p_\theta \nabla \log p_\theta^\top]$）能将椭圆等高线一次性白化为条件数等于 $1$ 的正圆球面；但十亿参数下 $O(N^2)$ 存储与 $O(N^3)$ 求逆的计算墙使其无法直接落地。现代结构化优化器通过“范数约束最速下降”与“矩阵因子预条件”在二维权重空间上突破了这一瓶颈，三层几何演进如下图所示。

![从标量逐元素对角缩放、双侧克罗内克积矩阵预条件到牛顿—舒尔茨无求逆正交化谱白化（Muon）的三层几何演进对照。](fig/matrix_precond.svg){width=95%}

任意单步更新均可统一表述为在范数 $\|\cdot\|$ 约束步幅下寻找一阶近似下降最快的方向 $\Delta \theta^* = \arg\min_{\|\Delta \theta\| \le \eta} \langle g_t, \Delta \theta \rangle$。欧氏二范数导出普通负梯度，无穷范数导出逐坐标符号梯度 $-\eta \operatorname{sign}(g_t)$（稳态 Adam 的原型），曲率矩阵诱导的马氏范数则导出预条件梯度。

第一条结构化路线是双侧克罗内克积（Kronecker product，$\otimes$）近似，代表为 K-FAC（Martens 与 Grosse，2015 年）与 Shampoo（Gupta 等，2018 年）。利用线性层 $y = W x$ 单样本梯度 $G = g_y x^\top$ 的外积结构，无需构造 $(m n) \times (m n)$ 全矩阵，仅分别维护 $m \times m$ 左行统计矩阵 $L_t$（累积 $G_t G_t^\top$）与 $n \times n$ 右列统计矩阵 $R_t$（累积 $G_t^\top G_t$），从两侧夹乘更新 $W_t = W_{t-1} - \eta L_t^{-1/4} G_t R_t^{-1/4}$（后续 SOAP 进一步在 $L_t, R_t$ 特征基上运行 Adam）。存储降至 $O(m^2 + n^2)$，但每隔数十步求矩阵负四分之一次幂仍需单精度特征分解与跨卡同步。

第二条高度适配张量核心硬件的前沿路线，是在矩阵谱范数（spectral norm，即最大奇异值 $\|\Delta W\|_{\text{op}} = \sigma_{\max}(\Delta W)$）约束下取最速下降，代表为近年在大模型预训练中兴起的 Muon（Momentum Orthogonalized by Newton-Schulz）优化器[^muon-note]。由于 $\|\Delta W x\|_2 \le \|\Delta W\|_{\text{op}} \|x\|_2$，约束谱范数恰能直接限定每层输出特征表示的单步最大偏移。设动量矩阵奇异值分解为 $M_t = U \Sigma V^\top$，谱范数约束下的最速下降解析解正是极分解正交因子

$$\Delta W^* = - \eta \, U V^\top = - \eta \, \operatorname{Ortho}(M_t)$$

神经网络梯度矩阵通常呈低有效秩，少数大奇异值独占能量；映射 $U \Sigma V^\top \mapsto U V^\top$ 将全体非零奇异值统一压平为 $1$（谱空间白化），大幅提速低奇异值稀有特征方向的学习。为避开不支持半精度加速的奇异值分解（SVD），Muon 先按弗罗贝尼乌斯范数归一化 $X_0 = M_t / (\|M_t\|_F + \epsilon)$ 使奇异值落入 $(0, 1]$，再执行 5 步无求逆五次牛顿—舒尔茨多项式迭代（Newton-Schulz iteration）

$$X_{k + 1} = a X_k + b (X_k X_k^\top) X_k + c (X_k X_k^\top)^2 X_k$$

该递推保持左右奇异向量不变，等价于对各奇异值复合多项式 $a \sigma + b \sigma^3 + c \sigma^5$；取调优系数 $(3.4445, -4.7750, 2.0315)$ 仅需 5 步纯 BF16 矩阵乘即可将奇异值推至 $1$ 附近，额外算力不足总训练量的 $1\%$ 且省去二阶矩 $v$（每参数省 $4$ 字节显存）[^norm-opt-note]。配套代码 `code/optimizers.py` 中的示意实现如下。

[^muon-note]: 谱范数最速下降与模块化对偶理论由 Jeremy Bernstein 与 Laker Newhouse 系统阐明，Keller Jordan 等（2024 年）设计了五次牛顿—舒尔茨迭代 Muon 优化器，并在 Moonlight 等百亿级大模型预训练中得到规模化验证。

[^norm-opt-note]: 与之互补的还有固定范数或按层范数校准步长的优化器（如超球面行归一化更新与 LARS / LAMB），通过约束权重范数防止深层输出尺度漂移。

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

当行数大于列数时，代码先转置以取较短维度计算 $A = X X^\top$（大模型跨宽度应用时还需乘形状因子 $\sqrt{\max(m, n)}$ 并配解耦权重衰减）。在 `code/test.py` 中，奇异值跨度达 $100$ 倍的旋转矩阵经 $5$ 步迭代后各列范数即汇聚至 $[0.713, 0.742]$，最大非对角内积降至 $0.0465$。工程上须注意几何边界，Muon 专用于隐藏层稠密二维线性权重，而一维归一化参数、偏置及按行独立检索的词嵌入表与分类头仍交由 AdamW 分工更新。

## 梯度噪声尺度、学习率调度与最大更新参数化

将训练扩展至数据并行集群（见 8.1.3）时，首要问题是全局批大小（global batch size）$B$ 的有效上限。设单样本梯度独立同分布，期望为真实梯度 $g$，单样本协方差为 $\Sigma$，则 $B$ 个样本的小批量均值梯度 $\hat{g}_B$ 满足

$$\mathbb{E}[\hat{g}_B] = g, \qquad \operatorname{Cov}(\hat{g}_B) = \frac{1}{B} \Sigma$$

采样噪声总能量 $\operatorname{tr}(\Sigma) / B$ 与真实信号能量 $\|g\|_2^2$ 的平衡点定义了 McCandlish 等（2018 年）提出的梯度噪声尺度 $\mathcal{B}_{\text{noise}} = \operatorname{tr}(\Sigma) / \|g\|_2^2$（曲率加权形式为 $\operatorname{tr}(H \Sigma) / (g^\top H g)$），其量纲恰为批大小，直接给出临界批大小（critical batch size）$B_{\text{crit}} \approx \mathcal{B}_{\text{noise}}$。达到目标损失所需的更新步数 $S(B)$ 与总消耗样本数 $E(B) = B \cdot S(B)$ 服从双曲折中律

$$\frac{S(B)}{S_{\min}} \approx 1 + \frac{B_{\text{crit}}}{B}, \qquad \frac{E(B)}{E_{\min}} \approx 1 + \frac{B}{B_{\text{crit}}}$$

当 $B \ll B_{\text{crit}}$ 时，梯度受采样噪声掩盖，批大小翻倍使方差减半、信噪比翻倍，允许放大步长令步数 $S(B)$ 近似减半而总样本算力 $E(B) \approx E_{\min}$ 基本不变，增加数据并行卡可近似线性缩短训练时间；一旦 $B \gg B_{\text{crit}}$，随机噪声早已被滤除，步长受限于确定性海森最大曲率 $2 / \lambda_{\max}$，继续扩批无法再减步数（$S(B) \to S_{\min}$），只会令总消耗算力白白翻倍！值得留意的是，随着训练从随机初始化逐步收敛，损失下降使真实梯度范数 $\|g\|_2$ 持续减小，分母变小推动梯度噪声尺度 $B_{\text{crit}}$ 在训练中后期增大数倍至数十倍；现代超大规模预训练据此常采用批大小渐进放大（batch size rampup）策略，在训练早期用较小批量快速跨过陡坡，待进入中后期高噪声比区间后再成倍调大全局批大小以吞吐更多并行算力。

在 $B \lesssim B_{\text{crit}}$ 区间内将批大小放大 $k$ 倍至 $k B_0$ 时，对 SGD 与动量法而言，$1$ 步大批量近似等价于累加 $k$ 步同向小批量，适用线性缩放法则 $\eta(k B_0) = k \eta(B_0)$；而对每步更新已被 $\sqrt{\hat{v}_t}$ 归一化的 AdamW 或处于高噪声主导区时，$k$ 步零均值噪声游走的标准差按 $\sqrt{k}$ 增长，采用平方根缩放法则 $\eta(k B_0) = \sqrt{k} \, \eta(B_0)$ 更为稳健。

时间维上，现代训练普遍采用“初期线性预热（linear warmup）衔接余弦退火（cosine annealing）”的学习率调度，其与临界批量及跨宽度迁移的整体关系如下图所示。

![临界批大小的数据并行收益边界（左）、线性预热衔接余弦退火的学习率调度曲线（中），以及标准参数化对比最大更新参数化 $\mu\text{P}$ 的跨宽度最优学习率迁移特性（右）。](fig/batch_lr_mup.svg){width=95%}

前 $T_{\text{warm}}$ 步将学习率从 $0$ 线性升至 $\eta_{\max}$，作用在于训练刚启动时权重处于陡峭随机区，且 Adam 二阶矩 $\hat{v}_t$ 仅累积了寥寥数批样本、统计方差极大，预热期防止偶发极小分母制造异常巨步冲垮激活。越过峰值后，余弦退火在总步数 $T_{\text{total}}$ 内平滑降至底值 $\eta_{\min}$（常取 $0.1 \eta_{\max}$）[^wsd-note]

$$\eta_t = \eta_{\min} + \frac{1}{2} (\eta_{\max} - \eta_{\min}) \left(1 + \cos\!\left(\pi \frac{t - T_{\text{warm}}}{T_{\text{total}} - T_{\text{warm}}}\right)\right), \qquad T_{\text{warm}} < t \le T_{\text{total}}$$

配套代码 `code/optimizers.py` 中的 `warmup_cosine_lr` 如下所示。

[^wsd-note]: 在总词元预算未预先锁定的持续预训练中，近年还常用“预热—恒定—快速退火”（WSD）调度，主干阶段保持恒定高学习率以便随时取检查点分支快速退火收尾。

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

空间维规模扩展上，百亿至千亿大模型不可能直接在全尺寸上做学习率网格搜索，工业界亟需在窄代理模型（如宽度 $d_0 = 256$）上调好超参数后直接迁移至宽大模型（如 $d = 4096$）。然而在标准参数化（SP，全网共用与宽度无关的同一学习率）下，模型加宽 $16$ 倍会导致最优学习率剧烈左移（上图右栏红虚线）。Yang 等提出的最大更新参数化（Maximal Update Parameterization，简称 $\mu\text{P}$）揭示了根源，初始化时随机权重 $W_{\ell, 0}$ 与输入激活 $h_{\ell-1}$ 统计独立，$d$ 项内积按 $\sqrt{d}$ 增长，故标准差 $1 / \sqrt{d}$ 可维持初始激活为 $\Theta(1)$；但经 AdamW 更新后，权重增量 $\Delta W_\ell$ 由输入激活外积梯度生成，与 $h_{\ell-1}$ 高度相干共线，$d$ 项同号内积 $\Delta W_\ell h_{\ell-1}$ 改为按大数定律随宽度线性增长为 $\Theta(d \cdot \eta_{\text{hidden}})$！若 $\eta_{\text{hidden}}$ 不随宽度反比缩小，加宽模型立即激活爆炸；反之若把全网学习率统一除以 $d$，仅做单行查表、无 $d$ 项内积求和的输入词嵌入层又会更新停滞。

记宽度放大倍数为 $m = d / d_0$，$\mu\text{P}$ 通过要求各层初始化与每步特征激活增量均严格保持 $\Theta(1)$，给出了 AdamW 下按层角色区分的精确缩放处方（注意力缩放因子亦同步改为 $1 / d_{\text{head}}$），如下表所示。

| 参数层角色与维度 | SP 初始化标准差 | SP 下 AdamW 学习率 | $\mu\text{P}$ 初始化标准差（$m = d / d_0$） | $\mu\text{P}$ 下 AdamW 单层学习率 |
|---|---|---|---|---|
| 输入词嵌入层（$V \to d$） | $\sigma_0$ | $\eta_{\text{base}}$ | $\sigma_0$（保持 $\Theta(1)$） | $\eta_{\text{base}}$（查表无内积求和，不变） |
| 隐藏线性层（$d \to d$） | $\sigma_0 / \sqrt{m}$ | $\eta_{\text{base}}$（激活按 $m$ 爆炸） | $\sigma_0 / \sqrt{m}$ | $\eta_{\text{base}} / m$（抵消 $d$ 项相干内积放大） |
| 输出读出层（$d \to V$） | $\sigma_0 / \sqrt{m}$ | $\eta_{\text{base}}$（输出发散） | $\sigma_0 / m$（或输出乘 $1 / m$） | $\eta_{\text{base}} / m$（保持对数几率增量为 $\Theta(1)$） |

按上表缩放后，不同宽度模型在基础学习率 $\eta_{\text{base}}$ 轴上的最优谷底精确对齐，窄代理模型调出的 $\eta_{\text{base}}^*$ 可零样本迁移至百倍大模型。以 `code/test.py` 中的典型工程迁移参数为例，若先在隐藏层宽度 $d_0 = 256$ 的小型代理模型上网格搜索得出最优基础学习率为 $\eta_{\text{base}}^* = 1.6 \times 10^{-3}$，当扩展至隐藏层宽度 $d = 4096$（宽度放大倍数 $m = 4096 / 256 = 16$）的 $70$ 亿参数正式模型时，输入词嵌入层继续保持 $1.6 \times 10^{-3}$ 的学习率不变，而全部中间隐藏线性层与末端分类读出层的学习率则精确折算为 $1.6 \times 10^{-3} / 16 = 1.0 \times 10^{-4}$。配套代码中的 `mup_layer_lrs_and_memory` 浓缩了该按层折算与分片显存账本逻辑，如下所示。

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

最后需要强调新型优化器的科学评测准则。严谨的基准对比（如 AlgoPerf 规范）须遵守三条准则，第一是为每个参评优化器各自独立扫描最优学习率、权重衰减与预热参数，比较调优包络线而非沿用偏袒某一方的固定超参数；第二是以真实挂钟时间与总浮点算力（计入矩阵预条件与通信开销）为标尺；第三是在多个跨越数量级的模型与数据规模上拟合缩放曲线（见 6.2.2），检验其能否稳定带来算力乘数节省。至此，6.1.1 至 6.1.3 已筑牢通用深度学习的表示、求导与寻优地基，6.1.4 与 6.1.5 将转向面向图像、序列与图拓扑的领域结构化网络。

## 本节核心问题参考解答

对应开篇学习目标中的四组核心问题，下面给出简明参考解答，供学完本小节后对照自检。

关于狭长峡谷震荡、动量阻尼与 Adam 偏置校正，在海森条件数 $\kappa = \lambda_{\max} / \lambda_{\min} \gg 1$ 的峡谷中，朴素 SGD 受陡轴稳定性限制必须取 $\eta < 2 / \lambda_{\max}$，导致陡轴来回弹跳而缓轴每步仅缩减约 $2 / \kappa$。动量法用梯度指数滑动平均抵消正负交替分量并累加同向分量（NAG 先迈惯性前瞻步再求导以抑制过冲）。Adam 因零初值 $m_0 = 0, v_0 = 0$ 会令初期矩估计严重偏向零（如 $\beta_2 = 0.999$ 时首步 $v_1$ 仅为真实值千分之一，未校正会使步长暴涨），须除以 $(1 - \beta_1^t)$ 与 $(1 - \beta_2^t)$ 校正后再按 $\hat{m}_t / (\sqrt{\hat{v}_t} + \epsilon)$ 对齐各维步幅。

关于耦合 $L_2$ 正则与解耦 AdamW 的差异及 $16$ 字节显存账本，将 $\lambda \theta_{t-1}$ 混入 Adam 梯度会在更新时被 $\sqrt{\hat{v}_t}$ 除掉，使大梯度活跃参数有效衰减微弱；AdamW 仅用纯损失梯度统计 $m_t, v_t$ 并独立扣减 $-\eta \lambda \theta_{t-1}$，保证全参数均匀相对衰减。混合精度训练中，每参数需常驻半精度权重 $2\text{ B}$、半精度梯度 $2\text{ B}$、防微小步进尾数舍入归零的单精度主权重 $4\text{ B}$、单精度 $m$ $4\text{ B}$ 与 $v$ $4\text{ B}$，合计 $16\text{ B}$（$70$ 亿参数达 $112\text{ GB}$，催生 8.1.4 的分布式状态分片）。

关于从对角缩放到克罗内克预条件与 Muon 谱白化，对角方法把二维权重拍平，无法消除跨行列旋转耦合；全矩阵牛顿法与自然梯度受阻于 $O(N^2)$ 存储与 $O(N^3)$ 求逆。K-FAC 与 Shampoo 以左右小矩阵克罗内克积近似全曲率；Muon 则在谱范数约束下对二维隐藏层动量 $M_t = U \Sigma V^\top$ 执行 5 步无求逆五次牛顿—舒尔茨纯矩阵乘迭代，在半精度张量核心上逼近正交因子 $U V^\top$ 将全体奇异值压平至 $1$ 附近，词嵌入表与一维参数仍交由 AdamW 更新。

关于临界批大小、预热退火与最大更新参数化 $\mu\text{P}$，小批量梯度协方差按 $\Sigma / B$ 衰减，临界批大小 $B_{\text{crit}} \approx \operatorname{tr}(\Sigma) / \|g\|_2^2$ 界定了并行边界，$B \ll B_{\text{crit}}$ 时扩批配线性（SGD）或平方根（AdamW）学习率缩放可成比例减步数，$B \gg B_{\text{crit}}$ 时噪声耗尽、继续扩批只浪费算力。初期线性预热保护高方差二阶矩，随后余弦退火平滑收敛。跨宽度扩展时，$\mu\text{P}$ 保持词嵌入层学习率不变、将隐藏层与读出层 AdamW 学习率按宽度比 $d_0 / d$ 反比缩放以抵消相干内积放大，实现窄代理模型向百倍大模型的零样本超参数迁移。

## 参考来源

- Boris T. Polyak，Some Methods of Speeding Up the Convergence of Iteration Methods，《USSR Computational Mathematics and Mathematical Physics》（1964 年），重球动量法的提出与病态条件数加速分析；Yurii Nesterov，A Method for Solving the Convex Programming Problem with Convergence Rate $O(1/k^2)$，《Soviet Mathematics Doklady》（1983 年），涅斯捷罗夫前瞻加速梯度理论
- Diederik P. Kingma 与 Jimmy Ba，Adam, A Method for Stochastic Optimization，《International Conference on Learning Representations》（ICLR，2015 年），一阶与二阶矩融合估计及初期零偏置校正；Ilya Loshchilov 与 Frank Hutter，Decoupled Weight Decay Regularization（ICLR，2019 年），解耦权重衰减优化器 AdamW 与余弦退火调度
- James Martens 与 Roger Grosse，Optimizing Neural Networks with Kronecker-factored Approximate Curvature（ICML，2015 年），以及 Vineet Gupta、Tomer Koren 与 Yoram Singer，Shampoo, Preconditioned Stochastic Tensor Optimization（ICML，2018 年），双侧克罗内克积张量预条件方法
- Jeremy Bernstein 与 Laker Newhouse，Old Optimizer, New Norm, An Anthology（arXiv 2409.20325，2024 年），以及 Keller Jordan 等，Muon, An Optimizer for Hidden Layers in Neural Networks（2024 年技术报告）与 Jingyuan Liu 等，Muon is Scalable for LLM Training（arXiv 2502.16982，2025 年），谱范数最速下降与牛顿—舒尔茨无求逆正交化矩阵优化器
- Sam McCandlish、Jared Kaplan、Dario Amodei 等，An Empirical Model of Large-Batch Training（arXiv 1812.06162，2018 年），梯度噪声尺度与临界批大小理论；Greg Yang、Edward J. Hu 等，Tensor Programs V, Tuning Large Neural Networks via Zero-Shot Hyperparameter Transfer（arXiv 2203.03466，2022 年），最大更新参数化 $\mu\text{P}$ 与零样本跨规模调参迁移
