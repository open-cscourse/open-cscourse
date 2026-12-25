# 自动微分

## 从手写反向到自动微分的逻辑脉络

<!-- 大纲 为什么需要自动微分 -->

![](fig/roadmap.svg){width=78%}

7.2.1 的两层异或网络仍依赖手写反向传播，难以扩展至百万至千亿参数模型。本节从求导方法排除出发，依次阐明前向与反向模式分工、张量级求导与数值稳定，最终落到框架工程实现与显存权衡。

## 四种求导方法对比与自动微分原理

<!-- 大纲 求导方法的排除与选择 -->

![](fig/methods.svg){width=88%}

手动求导难以维护，数值微分受限于截断与舍入误差且需 $O(n)$ 遍前向，符号微分易致表达式膨胀且难支持控制流。自动微分在运行时计算图上逐算子应用精确局部规则并复用中间数值，兼顾精度、效率与通用性。

## 前向模式与反向模式的计算方向分工

<!-- 大纲 前向模式与反向模式 -->

![](fig/modes.svg){width=76%}

设 $f: \mathbb{R}^n \to \mathbb{R}^m$ 的雅可比矩阵为 $J_f \in \mathbb{R}^{m \times n}$。前向模式单次计算雅可比向量积 $J_f v$（全图需 $n$ 遍、额外存储 $O(1)$）；反向模式单次计算向量雅可比乘积 $u^\top J_f$（全图需 $m$ 遍）。深度学习训练满足 $m = 1 \ll n$，因此普遍选用反向模式。

## 对偶数实现前向模式切向导数传播

```python
class Dual:
    """对偶数 (val, dot)，同时携带节点数值与沿指定输入方向的切向导数。"""

    def __init__(self, val, dot=0.0):
        self.val = float(val)
        self.dot = float(dot)

    def __add__(self, other):
        other = other if isinstance(other, Dual) else Dual(other)
        return Dual(self.val + other.val, self.dot + other.dot)

    def __mul__(self, other):
        other = other if isinstance(other, Dual) else Dual(other)
        return Dual(self.val * other.val, self.dot * other.val + self.val * other.dot)
```

对偶数把节点数值与沿指定输入方向的切向导数打包同步运算。以 $y = \ln x_1 + x_1 x_2 - \sin x_2$ 在 $(2, 5)$ 为例，置 $(\dot{x}_1, \dot{x}_2) = (1, 0)$ 一遍前向即得 $\dot{y} = 5.5$，无需保存历史激活。

## 张量算子的局部反向规则与数值稳定

<!-- 大纲 张量梯度与数值稳定 -->

![](fig/tensor_vjp.svg){width=90%}

框架直接在张量粒度定义局部 VJP，避免构造巨型显式雅可比矩阵。矩阵乘法反向复用矩阵乘核函数，广播前向扇出对应反向沿广播轴求和归约；Softmax 交叉熵经最大值平移与联合化简后直接给出有界梯度 $p_i - y_i$。

## 稳定化 Softmax 交叉熵的联合梯度实现

```python
def stable_softmax_cross_entropy(logits, target_idx):
    """利用最大值平移技巧计算稳定的 Softmax 交叉熵损失及其对数几率梯度。"""
    m = max(logits)
    shifted = [z - m for z in logits]
    exps = [math.exp(z) for z in shifted]
    denom = sum(exps)
    probs = [e / denom for e in exps]
    loss = -shifted[target_idx] + math.log(denom)
    grad = [p - (1.0 if i == target_idx else 0.0) for i, p in enumerate(probs)]
    return loss, grad
```

减去最大得分保证指数自变量非正且分母不小于 $1$，消除上溢与下溢；联合反向绕开对极小概率求倒数的不稳定步骤。在输入 `[1000.0, 1001.0, 999.0]` 上朴素指数直接溢出，稳定实现精准给出损失约 `0.4076`。

## 逆拓扑排序与多分支梯度累加

<!-- 大纲 工程实现与反向遍历 -->

![](fig/tape_topo.svg){width=84%}

算子重载动态磁带兼容宿主控制流，源码变换利于静态编译优化。无论哪种路线，反向遍历均须先做后序深度优先拓扑排序，再按逆拓扑序执行 `+=` 梯度累加，确保每节点仅遍历一次。

## 激活显存瓶颈与分段检查点重计算

<!-- 大纲 激活重计算与显存权衡 -->

![](fig/checkpoint.svg){width=76%}

反向模式须保存前向激活以供求导，显存随深度 $L$ 呈 $O(L)$ 增长。分段检查点仅在段边界保留激活并在反向到达时局部重算段内前向，取段长 $k \approx \sqrt{L}$ 可将峰值激活显存压至 $O(\sqrt{L})$，额外计算增幅不超过约三分之一。
