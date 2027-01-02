"""微张量反向自动微分与激活检查点引擎（纯 Python 3 标准库实现）。

提供以下核心教学组件：
1. ActivationMemoryTracker：按引用计数精确统计前向/重算/反向期间的活跃激活元素数与 FLOPs。
2. Tensor：支持广播规约、矩阵乘法、ReLU、LayerNorm 与 Softmax+CrossEntropy 的动态计算图反向自动微分引擎。
3. ResidualMLPBlock 与 DeepResidualMLP：可配置深度 L 的残差多层感知机。
4. 三种反向传播执行策略：
   - standard：标准反向传播，O(L) 峰值激活显存，1.00x 计算开销。
   - sqrt_segment：每 sqrt(L) 层分段检查点，O(sqrt(L)) 峰值激活显存，约 1.33x 计算开销。
   - full_recompute：仅保留根输入边界的全层重算检查点，O(1) 边界与峰值显存，O(L^2) 重算开销。
"""

from __future__ import annotations

from contextlib import contextmanager
from dataclasses import dataclass
import math
import random
from typing import Callable, Dict, List, Optional, Sequence, Tuple


def _prod(shape: Sequence[int]) -> int:
    total = 1
    for dim in shape:
        total *= dim
    return total


def _compute_strides(shape: Tuple[int, ...]) -> Tuple[int, ...]:
    if not shape:
        return ()
    strides = [1] * len(shape)
    for i in range(len(shape) - 2, -1, -1):
        strides[i] = strides[i + 1] * shape[i + 1]
    return tuple(strides)


def _broadcast_shapes(a: Tuple[int, ...], b: Tuple[int, ...]) -> Tuple[int, ...]:
    nd = max(len(a), len(b))
    pa = (1,) * (nd - len(a)) + a
    pb = (1,) * (nd - len(b)) + b
    out: List[int] = []
    for da, db in zip(pa, pb):
        if da == db:
            out.append(da)
        elif da == 1:
            out.append(db)
        elif db == 1:
            out.append(da)
        else:
            raise ValueError(f"无法广播形状 {a} 与 {b}")
    return tuple(out)


def _broadcast_index_strides(
    shape: Tuple[int, ...], out_shape: Tuple[int, ...]
) -> Tuple[int, ...]:
    pad = len(out_shape) - len(shape)
    padded = (1,) * pad + shape
    raw_strides = _compute_strides(padded)
    return tuple(0 if d == 1 else s for d, s in zip(padded, raw_strides))


def reduce_broadcast_grad(
    grad: List[float], grad_shape: Tuple[int, ...], target_shape: Tuple[int, ...]
) -> List[float]:
    """将上游梯度沿广播维度规约回目标张量形状。"""
    if grad_shape == target_shape:
        return grad[:]
    target_numel = _prod(target_shape)
    if not target_shape:
        return [sum(grad)]
    out = [0.0] * target_numel
    t_strides = _broadcast_index_strides(target_shape, grad_shape)
    g_strides = _compute_strides(grad_shape)
    nd = len(grad_shape)
    for idx, val in enumerate(grad):
        rem = idx
        t_idx = 0
        for axis in range(nd):
            coord = rem // g_strides[axis]
            rem %= g_strides[axis]
            t_idx += coord * t_strides[axis]
        out[t_idx] += val
    return out


class ActivationMemoryTracker:
    """精确追踪活跃激活张量元素数（峰值显存）与各阶段浮点运算量（FLOPs）。"""

    def __init__(self) -> None:
        self.live_elements: int = 0
        self.peak_elements: int = 0
        self.forward_flops: int = 0
        self.recompute_flops: int = 0
        self.backward_flops: int = 0
        self.phase: str = "forward"
        self._refcounts: Dict[int, int] = {}
        self._numels: Dict[int, int] = {}
        self.timeline: List[Tuple[str, str, int]] = []

    @property
    def total_flops(self) -> int:
        return self.forward_flops + self.recompute_flops + self.backward_flops

    def set_phase(self, phase: str) -> None:
        if phase not in ("forward", "recompute", "backward"):
            raise ValueError(f"未知追踪阶段: {phase}")
        self.phase = phase

    def retain(self, tensor: "Tensor", label: str = "") -> None:
        """为计算图保存的激活张量或检查点边界增加引用计数。"""
        if tensor.is_param:
            return
        tid = id(tensor)
        count = self._refcounts.get(tid, 0)
        if count == 0:
            self._numels[tid] = tensor.numel
            self.live_elements += tensor.numel
            if self.live_elements > self.peak_elements:
                self.peak_elements = self.live_elements
            if label:
                self.timeline.append((self.phase, label, self.live_elements))
        self._refcounts[tid] = count + 1

    def release(self, tensor: "Tensor", label: str = "") -> None:
        """释放不再需要的激活张量或检查点引用，引用归零时回收统计额度。"""
        if tensor.is_param:
            return
        tid = id(tensor)
        count = self._refcounts.get(tid, 0)
        if count <= 0:
            return
        if count == 1:
            del self._refcounts[tid]
            numel = self._numels.pop(tid)
            self.live_elements -= numel
            if label:
                self.timeline.append((self.phase, label, self.live_elements))
        else:
            self._refcounts[tid] = count - 1

    def record_transient(self, numel: int) -> None:
        """记录无梯度前向期间单层瞬态缓冲对峰值显存的贡献。"""
        if self.live_elements + numel > self.peak_elements:
            self.peak_elements = self.live_elements + numel

    def record_flops(self, count: int) -> None:
        if count <= 0:
            return
        if self.phase == "forward":
            self.forward_flops += count
        elif self.phase == "recompute":
            self.recompute_flops += count
        else:
            self.backward_flops += count


_GRAD_ENABLED: bool = True
_ACTIVE_TRACKER: Optional[ActivationMemoryTracker] = None


@contextmanager
def no_grad():
    """关闭自动微分构图，前向仅执行数值计算而不保留中间激活。"""
    global _GRAD_ENABLED
    prev = _GRAD_ENABLED
    _GRAD_ENABLED = False
    try:
        yield
    finally:
        _GRAD_ENABLED = prev


@contextmanager
def track_memory(tracker: Optional[ActivationMemoryTracker]):
    """绑定当前线程上下文中的活跃激活显存与 FLOPs 追踪器。"""
    global _ACTIVE_TRACKER
    prev = _ACTIVE_TRACKER
    _ACTIVE_TRACKER = tracker
    try:
        yield tracker
    finally:
        _ACTIVE_TRACKER = prev


def _record_flops(count: int) -> None:
    if _ACTIVE_TRACKER is not None:
        _ACTIVE_TRACKER.record_flops(count)


def _retain_saved(tensors: Sequence["Tensor"], label: str = "") -> Tuple["Tensor", ...]:
    saved = tuple(tensors)
    if _ACTIVE_TRACKER is not None:
        for t in saved:
            _ACTIVE_TRACKER.retain(t, label=label)
    return saved


def _release_saved(tensors: Sequence["Tensor"], label: str = "") -> None:
    if _ACTIVE_TRACKER is not None:
        for t in tensors:
            _ACTIVE_TRACKER.release(t, label=label)


def _record_transient(numel: int) -> None:
    if _ACTIVE_TRACKER is not None and not _GRAD_ENABLED:
        _ACTIVE_TRACKER.record_transient(numel)


class Tensor:
    """支持动态计算图、广播梯度规约与引用计数激活释放的微张量。"""

    def __init__(
        self,
        data: Sequence[float],
        shape: Tuple[int, ...],
        requires_grad: bool = False,
        is_param: bool = False,
        op: str = "",
        parents: Tuple["Tensor", ...] = (),
        saved: Tuple["Tensor", ...] = (),
    ) -> None:
        self.data: List[float] = [float(x) for x in data]
        self.shape: Tuple[int, ...] = tuple(shape)
        if len(self.data) != _prod(self.shape):
            raise ValueError(
                f"数据长度 {len(self.data)} 与形状 {self.shape} 不匹配"
            )
        self.requires_grad: bool = bool(requires_grad and (_GRAD_ENABLED or is_param or not parents))
        self.is_param: bool = bool(is_param)
        self.grad: Optional[List[float]] = None
        self._op: str = op
        self._parents: Tuple[Tensor, ...] = parents if self.requires_grad else ()
        self._saved: Tuple[Tensor, ...] = saved if self.requires_grad else ()
        self._backward: Callable[[], None] = lambda: None
        self._backward_calls: int = 0

    @property
    def numel(self) -> int:
        return len(self.data)

    @classmethod
    def zeros(
        cls, shape: Tuple[int, ...], requires_grad: bool = False, is_param: bool = False
    ) -> "Tensor":
        return cls([0.0] * _prod(shape), shape, requires_grad=requires_grad, is_param=is_param)

    @classmethod
    def ones(
        cls, shape: Tuple[int, ...], requires_grad: bool = False, is_param: bool = False
    ) -> "Tensor":
        return cls([1.0] * _prod(shape), shape, requires_grad=requires_grad, is_param=is_param)

    @classmethod
    def randn(
        cls,
        shape: Tuple[int, ...],
        rng: random.Random,
        scale: float = 1.0,
        requires_grad: bool = False,
        is_param: bool = False,
    ) -> "Tensor":
        data = [rng.gauss(0.0, scale) for _ in range(_prod(shape))]
        return cls(data, shape, requires_grad=requires_grad, is_param=is_param)

    def detach(self, requires_grad: bool = False) -> "Tensor":
        return Tensor(self.data[:], self.shape, requires_grad=requires_grad, is_param=False)

    def zero_grad(self) -> None:
        self.grad = None

    def _accumulate_grad(self, incoming: List[float]) -> None:
        if self.grad is None:
            self.grad = incoming[:]
        else:
            g = self.grad
            for i in range(len(g)):
                g[i] += incoming[i]

    def __add__(self, other: "Tensor") -> "Tensor":
        out_shape = _broadcast_shapes(self.shape, other.shape)
        out_numel = _prod(out_shape)
        a_strides = _broadcast_index_strides(self.shape, out_shape)
        b_strides = _broadcast_index_strides(other.shape, out_shape)
        o_strides = _compute_strides(out_shape)
        nd = len(out_shape)
        out_data = [0.0] * out_numel
        if self.shape == other.shape:
            ad, bd = self.data, other.data
            for i in range(out_numel):
                out_data[i] = ad[i] + bd[i]
        else:
            ad, bd = self.data, other.data
            for idx in range(out_numel):
                rem = idx
                ai = bi = 0
                for axis in range(nd):
                    c = rem // o_strides[axis]
                    rem %= o_strides[axis]
                    ai += c * a_strides[axis]
                    bi += c * b_strides[axis]
                out_data[idx] = ad[ai] + bd[bi]
        _record_flops(out_numel)
        _record_transient(out_numel)

        req = _GRAD_ENABLED and (self.requires_grad or other.requires_grad)
        out = Tensor(
            out_data,
            out_shape,
            requires_grad=req,
            op="add",
            parents=(self, other) if req else (),
            saved=(),
        )

        if req:
            a_shape, b_shape = self.shape, other.shape

            def _backward() -> None:
                assert out.grad is not None
                if self.requires_grad:
                    ga = reduce_broadcast_grad(out.grad, out_shape, a_shape)
                    self._accumulate_grad(ga)
                    _record_flops(out_numel)
                if other.requires_grad:
                    gb = reduce_broadcast_grad(out.grad, out_shape, b_shape)
                    other._accumulate_grad(gb)
                    _record_flops(out_numel)

            out._backward = _backward
        return out

    def __sub__(self, other: "Tensor") -> "Tensor":
        return self + (-other)

    def __neg__(self) -> "Tensor":
        out_data = [-x for x in self.data]
        _record_flops(self.numel)
        _record_transient(self.numel)
        req = _GRAD_ENABLED and self.requires_grad
        out = Tensor(
            out_data,
            self.shape,
            requires_grad=req,
            op="neg",
            parents=(self,) if req else (),
            saved=(),
        )
        if req:
            def _backward() -> None:
                assert out.grad is not None
                self._accumulate_grad([-g for g in out.grad])
                _record_flops(self.numel)

            out._backward = _backward
        return out

    def __mul__(self, other: "Tensor") -> "Tensor":
        out_shape = _broadcast_shapes(self.shape, other.shape)
        out_numel = _prod(out_shape)
        a_strides = _broadcast_index_strides(self.shape, out_shape)
        b_strides = _broadcast_index_strides(other.shape, out_shape)
        o_strides = _compute_strides(out_shape)
        nd = len(out_shape)
        out_data = [0.0] * out_numel
        if self.shape == other.shape:
            ad, bd = self.data, other.data
            for i in range(out_numel):
                out_data[i] = ad[i] * bd[i]
        else:
            ad, bd = self.data, other.data
            for idx in range(out_numel):
                rem = idx
                ai = bi = 0
                for axis in range(nd):
                    c = rem // o_strides[axis]
                    rem %= o_strides[axis]
                    ai += c * a_strides[axis]
                    bi += c * b_strides[axis]
                out_data[idx] = ad[ai] * bd[bi]
        _record_flops(out_numel)
        _record_transient(out_numel)

        req = _GRAD_ENABLED and (self.requires_grad or other.requires_grad)
        saved_list: List[Tensor] = []
        if req:
            if self.requires_grad:
                saved_list.append(other)
            if other.requires_grad:
                saved_list.append(self)
        saved = _retain_saved(saved_list, label="mul") if req else ()
        out = Tensor(
            out_data,
            out_shape,
            requires_grad=req,
            op="mul",
            parents=(self, other) if req else (),
            saved=saved,
        )

        if req:
            a_shape, b_shape = self.shape, other.shape

            def _backward() -> None:
                assert out.grad is not None
                og = out.grad
                if self.requires_grad:
                    raw_a = [0.0] * out_numel
                    if out_shape == b_shape:
                        bd = other.data
                        for i in range(out_numel):
                            raw_a[i] = og[i] * bd[i]
                    else:
                        bd = other.data
                        for idx in range(out_numel):
                            rem = idx
                            bi = 0
                            for axis in range(nd):
                                c = rem // o_strides[axis]
                                rem %= o_strides[axis]
                                bi += c * b_strides[axis]
                            raw_a[idx] = og[idx] * bd[bi]
                    self._accumulate_grad(reduce_broadcast_grad(raw_a, out_shape, a_shape))
                    _record_flops(out_numel)
                if other.requires_grad:
                    raw_b = [0.0] * out_numel
                    if out_shape == a_shape:
                        ad = self.data
                        for i in range(out_numel):
                            raw_b[i] = og[i] * ad[i]
                    else:
                        ad = self.data
                        for idx in range(out_numel):
                            rem = idx
                            ai = 0
                            for axis in range(nd):
                                c = rem // o_strides[axis]
                                rem %= o_strides[axis]
                                ai += c * a_strides[axis]
                            raw_b[idx] = og[idx] * ad[ai]
                    other._accumulate_grad(reduce_broadcast_grad(raw_b, out_shape, b_shape))
                    _record_flops(out_numel)

            out._backward = _backward
        return out

    def matmul(self, other: "Tensor") -> "Tensor":
        """二维矩阵乘法 Y = X @ W，反向计算 dX = dY @ W^T 与 dW = X^T @ dY。"""
        if len(self.shape) != 2 or len(other.shape) != 2:
            raise ValueError(f"matmul 仅支持二维张量，收到 {self.shape} 与 {other.shape}")
        m, k = self.shape
        k2, n = other.shape
        if k != k2:
            raise ValueError(f"矩阵内维不匹配: {self.shape} @ {other.shape}")

        ad, bd = self.data, other.data
        out_data = [0.0] * (m * n)
        for i in range(m):
            row_a = i * k
            row_o = i * n
            for p in range(k):
                av = ad[row_a + p]
                row_b = p * n
                for j in range(n):
                    out_data[row_o + j] += av * bd[row_b + j]
        _record_flops(2 * m * k * n)
        _record_transient(m * n)

        req = _GRAD_ENABLED and (self.requires_grad or other.requires_grad)
        saved_list: List[Tensor] = []
        if req:
            if self.requires_grad:
                saved_list.append(other)
            if other.requires_grad:
                saved_list.append(self)
        saved = _retain_saved(saved_list, label="matmul") if req else ()
        out = Tensor(
            out_data,
            (m, n),
            requires_grad=req,
            op="matmul",
            parents=(self, other) if req else (),
            saved=saved,
        )

        if req:
            def _backward() -> None:
                assert out.grad is not None
                dy = out.grad
                if self.requires_grad:
                    dx = [0.0] * (m * k)
                    bd_loc = other.data
                    for i in range(m):
                        row_dy = i * n
                        row_dx = i * k
                        for p in range(k):
                            row_b = p * n
                            acc = 0.0
                            for j in range(n):
                                acc += dy[row_dy + j] * bd_loc[row_b + j]
                            dx[row_dx + p] = acc
                    self._accumulate_grad(dx)
                    _record_flops(2 * m * n * k)
                if other.requires_grad:
                    dw = [0.0] * (k * n)
                    ad_loc = self.data
                    for i in range(m):
                        row_a = i * k
                        row_dy = i * n
                        for p in range(k):
                            av = ad_loc[row_a + p]
                            row_dw = p * n
                            for j in range(n):
                                dw[row_dw + j] += av * dy[row_dy + j]
                    other._accumulate_grad(dw)
                    _record_flops(2 * k * m * n)

            out._backward = _backward
        return out

    def __matmul__(self, other: "Tensor") -> "Tensor":
        return self.matmul(other)

    def relu(self) -> "Tensor":
        out_data = [x if x > 0.0 else 0.0 for x in self.data]
        _record_flops(self.numel)
        _record_transient(self.numel)
        req = _GRAD_ENABLED and self.requires_grad
        saved = _retain_saved((self,), label="relu") if req else ()
        out = Tensor(
            out_data,
            self.shape,
            requires_grad=req,
            op="relu",
            parents=(self,) if req else (),
            saved=saved,
        )
        if req:
            def _backward() -> None:
                assert out.grad is not None
                dx = [g if x > 0.0 else 0.0 for x, g in zip(self.data, out.grad)]
                self._accumulate_grad(dx)
                _record_flops(self.numel)

            out._backward = _backward
        return out

    def sum(self) -> "Tensor":
        total = sum(self.data)
        _record_flops(self.numel)
        req = _GRAD_ENABLED and self.requires_grad
        out = Tensor(
            [total],
            (),
            requires_grad=req,
            op="sum",
            parents=(self,) if req else (),
            saved=(),
        )
        if req:
            numel = self.numel

            def _backward() -> None:
                assert out.grad is not None
                g = out.grad[0]
                self._accumulate_grad([g] * numel)
                _record_flops(numel)

            out._backward = _backward
        return out

    def mean(self) -> "Tensor":
        inv_n = 1.0 / self.numel
        total = sum(self.data) * inv_n
        _record_flops(self.numel + 1)
        req = _GRAD_ENABLED and self.requires_grad
        out = Tensor(
            [total],
            (),
            requires_grad=req,
            op="mean",
            parents=(self,) if req else (),
            saved=(),
        )
        if req:
            numel = self.numel

            def _backward() -> None:
                assert out.grad is not None
                g = out.grad[0] * inv_n
                self._accumulate_grad([g] * numel)
                _record_flops(numel)

            out._backward = _backward
        return out

    def layer_norm(
        self, gamma: "Tensor", beta: "Tensor", eps: float = 1e-5
    ) -> "Tensor":
        """沿最后一维执行层归一化（LayerNorm），保存标准化缓存 x_hat 与 inv_std。"""
        if len(self.shape) != 2:
            raise ValueError(f"layer_norm 期望二维输入 (B, D)，收到 {self.shape}")
        b, d = self.shape
        if gamma.shape != (d,) or beta.shape != (d,):
            raise ValueError(f"gamma/beta 形状须为 ({d},)")

        xd = self.data
        gd, bd_param = gamma.data, beta.data
        x_hat_data = [0.0] * (b * d)
        inv_std_data = [0.0] * b
        out_data = [0.0] * (b * d)

        for row in range(b):
            off = row * d
            mean = sum(xd[off : off + d]) / d
            var = 0.0
            for j in range(d):
                diff = xd[off + j] - mean
                var += diff * diff
            inv_std = 1.0 / math.sqrt(var / d + eps)
            inv_std_data[row] = inv_std
            for j in range(d):
                xh = (xd[off + j] - mean) * inv_std
                x_hat_data[off + j] = xh
                out_data[off + j] = xh * gd[j] + bd_param[j]
        _record_flops(5 * b * d)
        _record_transient(b * d)

        req = _GRAD_ENABLED and (
            self.requires_grad or gamma.requires_grad or beta.requires_grad
        )
        saved: Tuple[Tensor, ...] = ()
        x_hat_tensor: Optional[Tensor] = None
        inv_std_tensor: Optional[Tensor] = None
        if req:
            x_hat_tensor = Tensor(x_hat_data, (b, d), requires_grad=False)
            inv_std_tensor = Tensor(inv_std_data, (b, 1), requires_grad=False)
            saved = _retain_saved((x_hat_tensor, inv_std_tensor), label="layernorm")

        out = Tensor(
            out_data,
            (b, d),
            requires_grad=req,
            op="layernorm",
            parents=(self, gamma, beta) if req else (),
            saved=saved,
        )

        if req:
            assert x_hat_tensor is not None and inv_std_tensor is not None

            def _backward() -> None:
                assert out.grad is not None
                dy = out.grad
                xh_d = x_hat_tensor.data
                is_d = inv_std_tensor.data
                g_d = gamma.data
                if gamma.requires_grad:
                    dgamma = [0.0] * d
                    for row in range(b):
                        off = row * d
                        for j in range(d):
                            dgamma[j] += dy[off + j] * xh_d[off + j]
                    gamma._accumulate_grad(dgamma)
                    _record_flops(2 * b * d)
                if beta.requires_grad:
                    dbeta = [0.0] * d
                    for row in range(b):
                        off = row * d
                        for j in range(d):
                            dbeta[j] += dy[off + j]
                    beta._accumulate_grad(dbeta)
                    _record_flops(b * d)
                if self.requires_grad:
                    dx = [0.0] * (b * d)
                    for row in range(b):
                        off = row * d
                        inv_s = is_d[row]
                        sum_dyg = 0.0
                        sum_dyg_xh = 0.0
                        for j in range(d):
                            dyg = dy[off + j] * g_d[j]
                            sum_dyg += dyg
                            sum_dyg_xh += dyg * xh_d[off + j]
                        for j in range(d):
                            dyg = dy[off + j] * g_d[j]
                            dx[off + j] = (
                                inv_s * (d * dyg - sum_dyg - xh_d[off + j] * sum_dyg_xh) / d
                            )
                    self._accumulate_grad(dx)
                    _record_flops(5 * b * d)

            out._backward = _backward
        return out

    def build_topo(self) -> List["Tensor"]:
        """后序深度优先遍历构建拓扑序列，每个共享节点仅访问一次。"""
        topo: List[Tensor] = []
        visited: set[int] = set()

        def dfs(node: Tensor) -> None:
            nid = id(node)
            if nid in visited:
                return
            visited.add(nid)
            for parent in node._parents:
                dfs(parent)
            topo.append(node)

        dfs(self)
        return topo

    def backward(
        self,
        grad: Optional[List[float]] = None,
        release_graph: bool = True,
    ) -> List["Tensor"]:
        """按拓扑逆序执行向量-雅可比积（VJP），并在节点完成后释放保存激活。"""
        if grad is None:
            if self.numel != 1:
                raise ValueError("非标量张量调用 backward() 必须显式提供上游梯度 grad")
            self.grad = [1.0]
        else:
            if len(grad) != self.numel:
                raise ValueError(f"上游梯度长度 {len(grad)} 与张量元素数 {self.numel} 不匹配")
            self._accumulate_grad(grad)

        topo = self.build_topo()
        prev_phase = _ACTIVE_TRACKER.phase if _ACTIVE_TRACKER is not None else None
        if _ACTIVE_TRACKER is not None:
            _ACTIVE_TRACKER.set_phase("backward")
        try:
            for node in reversed(topo):
                if node.grad is None:
                    continue
                node._backward()
                node._backward_calls += 1
                if release_graph and node._saved:
                    _release_saved(node._saved, label=f"free:{node._op}")
                    node._saved = ()
        finally:
            if _ACTIVE_TRACKER is not None and prev_phase is not None:
                _ACTIVE_TRACKER.set_phase(prev_phase)
        return topo


def softmax_cross_entropy(logits: Tensor, targets: Sequence[int]) -> Tensor:
    """数值稳定的融合 Softmax + 交叉熵损失，反向保存概率张量 probs。"""
    if len(logits.shape) != 2:
        raise ValueError(f"logits 须为二维 (B, C)，收到 {logits.shape}")
    b, c = logits.shape
    if len(targets) != b:
        raise ValueError(f"targets 长度 {len(targets)} 与批大小 {b} 不匹配")

    ld = logits.data
    probs_data = [0.0] * (b * c)
    loss_sum = 0.0
    for row in range(b):
        off = row * c
        row_max = max(ld[off : off + c])
        exps = [math.exp(ld[off + j] - row_max) for j in range(c)]
        denom = sum(exps)
        for j in range(c):
            probs_data[off + j] = exps[j] / denom
        tgt = targets[row]
        loss_sum -= math.log(max(probs_data[off + tgt], 1e-30))
    loss_val = loss_sum / b
    _record_flops(4 * b * c)
    _record_transient(b * c)

    req = _GRAD_ENABLED and logits.requires_grad
    probs_tensor = Tensor(probs_data, (b, c), requires_grad=False) if req else None
    saved = _retain_saved((probs_tensor,), label="softmax_ce") if (req and probs_tensor) else ()
    out = Tensor(
        [loss_val],
        (),
        requires_grad=req,
        op="softmax_ce",
        parents=(logits,) if req else (),
        saved=saved,
    )

    if req:
        assert probs_tensor is not None
        targets_tuple = tuple(targets)

        def _backward() -> None:
            assert out.grad is not None
            scale = out.grad[0] / b
            dlogits = [p * scale for p in probs_tensor.data]
            for row in range(b):
                dlogits[row * c + targets_tuple[row]] -= scale
            logits._accumulate_grad(dlogits)
            _record_flops(2 * b * c)

        out._backward = _backward
    return out


class ResidualMLPBlock:
    """前置层归一化残差多层感知机块：y = x + ReLU(LN(x) @ W1 + b1) @ W2 + b2。"""

    def __init__(self, d_model: int, d_hidden: int, rng: random.Random) -> None:
        s1 = math.sqrt(2.0 / d_model) * 0.5
        s2 = math.sqrt(2.0 / d_hidden) * 0.5
        self.gamma = Tensor.ones((d_model,), requires_grad=True, is_param=True)
        self.beta = Tensor.zeros((d_model,), requires_grad=True, is_param=True)
        self.w1 = Tensor.randn((d_model, d_hidden), rng, scale=s1, requires_grad=True, is_param=True)
        self.b1 = Tensor.zeros((d_hidden,), requires_grad=True, is_param=True)
        self.w2 = Tensor.randn((d_hidden, d_model), rng, scale=s2, requires_grad=True, is_param=True)
        self.b2 = Tensor.zeros((d_model,), requires_grad=True, is_param=True)

    def parameters(self) -> List[Tensor]:
        return [self.gamma, self.beta, self.w1, self.b1, self.w2, self.b2]

    def forward(self, x: Tensor) -> Tensor:
        xn = x.layer_norm(self.gamma, self.beta)
        z1 = (xn @ self.w1) + self.b1
        a1 = z1.relu()
        z2 = (a1 @ self.w2) + self.b2
        return x + z2

    __call__ = forward


class DeepResidualMLP:
    """L 层深度残差 MLP 分类网络，用于对比标准反向传播与激活检查点策略。"""

    def __init__(
        self,
        num_layers: int,
        d_model: int,
        d_hidden: int,
        num_classes: int,
        seed: int = 42,
    ) -> None:
        rng = random.Random(seed)
        self.num_layers = num_layers
        self.d_model = d_model
        self.d_hidden = d_hidden
        self.num_classes = num_classes
        self.blocks = [ResidualMLPBlock(d_model, d_hidden, rng) for _ in range(num_layers)]
        s_head = math.sqrt(1.0 / d_model)
        self.w_head = Tensor.randn(
            (d_model, num_classes), rng, scale=s_head, requires_grad=True, is_param=True
        )
        self.b_head = Tensor.zeros((num_classes,), requires_grad=True, is_param=True)

    def parameters(self) -> List[Tensor]:
        params: List[Tensor] = []
        for blk in self.blocks:
            params.extend(blk.parameters())
        params.extend([self.w_head, self.b_head])
        return params

    def zero_grad(self) -> None:
        for p in self.parameters():
            p.zero_grad()


@dataclass
class RunMetrics:
    strategy: str
    num_layers: int
    segment_size: int
    loss: float
    peak_elements: int
    live_elements_after: int
    forward_flops: int
    recompute_flops: int
    backward_flops: int
    total_flops: int


def run_standard_step(
    model: DeepResidualMLP,
    x: Tensor,
    targets: Sequence[int],
) -> Tuple[float, RunMetrics]:
    """策略 1：标准反向传播，保留全部 L 层中间激活（O(L) 峰值显存，1x 前向计算）。"""
    model.zero_grad()
    tracker = ActivationMemoryTracker()
    with track_memory(tracker):
        tracker.set_phase("forward")
        h = x
        for blk in model.blocks:
            h = blk(h)
        logits = (h @ model.w_head) + model.b_head
        loss = softmax_cross_entropy(logits, targets)
        loss.backward(release_graph=True)

    return loss.data[0], RunMetrics(
        strategy="standard",
        num_layers=model.num_layers,
        segment_size=model.num_layers,
        loss=loss.data[0],
        peak_elements=tracker.peak_elements,
        live_elements_after=tracker.live_elements,
        forward_flops=tracker.forward_flops,
        recompute_flops=tracker.recompute_flops,
        backward_flops=tracker.backward_flops,
        total_flops=tracker.total_flops,
    )


def run_sqrt_checkpoint_step(
    model: DeepResidualMLP,
    x: Tensor,
    targets: Sequence[int],
    segment_size: Optional[int] = None,
) -> Tuple[float, RunMetrics]:
    """策略 2：分段激活检查点，默认每 sqrt(L) 层保存一次边界激活（O(sqrt(L)) 显存）。"""
    model.zero_grad()
    L = model.num_layers
    k = segment_size if segment_size is not None else max(1, int(math.isqrt(L)))
    segments: List[Tuple[int, int]] = [
        (start, min(start + k, L)) for start in range(0, L, k)
    ]

    tracker = ActivationMemoryTracker()
    with track_memory(tracker):
        tracker.set_phase("forward")
        checkpoints: List[Tensor] = []
        h = x.detach(requires_grad=False)
        with no_grad():
            for start, end in segments:
                checkpoints.append(h)
                tracker.retain(h, label=f"ckpt_seg_{start}")
                for idx in range(start, end):
                    h = model.blocks[idx](h)

        # 顶层分类头仅 1 层，直接开启自动微分并反传至 h_L
        h_top = h.detach(requires_grad=True)
        logits = (h_top @ model.w_head) + model.b_head
        loss = softmax_cross_entropy(logits, targets)
        loss_val = loss.data[0]
        loss.backward(release_graph=True)
        assert h_top.grad is not None
        upstream_grad = h_top.grad

        # 按段逆序：重算段内前向 -> 构建局部计算图 -> 反传并释放段内激活与检查点
        for seg_idx in range(len(segments) - 1, -1, -1):
            start, end = segments[seg_idx]
            ckpt = checkpoints[seg_idx]
            need_input_grad = (seg_idx > 0) or x.requires_grad
            seg_in = ckpt.detach(requires_grad=need_input_grad)
            tracker.set_phase("recompute")
            seg_h = seg_in
            for idx in range(start, end):
                seg_h = model.blocks[idx](seg_h)
            seg_h.backward(grad=upstream_grad, release_graph=True)
            tracker.release(ckpt, label=f"free_ckpt_{start}")
            if need_input_grad:
                assert seg_in.grad is not None
                upstream_grad = seg_in.grad
                if seg_idx == 0 and x.requires_grad:
                    x._accumulate_grad(upstream_grad)

    return loss_val, RunMetrics(
        strategy="sqrt_segment",
        num_layers=L,
        segment_size=k,
        loss=loss_val,
        peak_elements=tracker.peak_elements,
        live_elements_after=tracker.live_elements,
        forward_flops=tracker.forward_flops,
        recompute_flops=tracker.recompute_flops,
        backward_flops=tracker.backward_flops,
        total_flops=tracker.total_flops,
    )


def run_full_recompute_step(
    model: DeepResidualMLP,
    x: Tensor,
    targets: Sequence[int],
) -> Tuple[float, RunMetrics]:
    """策略 3：仅保留根输入 x_0 的全层重算检查点（O(1) 边界显存，O(L^2) 重算开销）。"""
    model.zero_grad()
    L = model.num_layers
    tracker = ActivationMemoryTracker()
    with track_memory(tracker):
        tracker.set_phase("forward")
        root_ckpt = x.detach(requires_grad=False)
        tracker.retain(root_ckpt, label="ckpt_root")
        h = root_ckpt
        with no_grad():
            for idx in range(L):
                h = model.blocks[idx](h)

        h_top = h.detach(requires_grad=True)
        logits = (h_top @ model.w_head) + model.b_head
        loss = softmax_cross_entropy(logits, targets)
        loss_val = loss.data[0]
        loss.backward(release_graph=True)
        assert h_top.grad is not None
        upstream_grad = h_top.grad

        # 逐层逆序反传：每次从根检查点无梯度重算至第 l 层，再单层构图反传并立即释放
        for layer_idx in range(L - 1, -1, -1):
            tracker.set_phase("recompute")
            cur = root_ckpt
            with no_grad():
                for prev in range(layer_idx):
                    cur = model.blocks[prev](cur)
            need_input_grad = (layer_idx > 0) or x.requires_grad
            layer_in = cur.detach(requires_grad=need_input_grad)
            layer_out = model.blocks[layer_idx](layer_in)
            layer_out.backward(grad=upstream_grad, release_graph=True)
            if need_input_grad:
                assert layer_in.grad is not None
                upstream_grad = layer_in.grad
                if layer_idx == 0 and x.requires_grad:
                    x._accumulate_grad(upstream_grad)
        tracker.release(root_ckpt, label="free_ckpt_root")

    return loss_val, RunMetrics(
        strategy="full_recompute",
        num_layers=L,
        segment_size=1,
        loss=loss_val,
        peak_elements=tracker.peak_elements,
        live_elements_after=tracker.live_elements,
        forward_flops=tracker.forward_flops,
        recompute_flops=tracker.recompute_flops,
        backward_flops=tracker.backward_flops,
        total_flops=tracker.total_flops,
    )


def numerical_gradient(
    fn: Callable[[], float], tensor: Tensor, eps: float = 1e-6
) -> List[float]:
    """用中心有限差分计算标量目标对张量每个分量的数值梯度。"""
    num_grad = [0.0] * tensor.numel
    for i in range(tensor.numel):
        orig = tensor.data[i]
        tensor.data[i] = orig + eps
        pos = fn()
        tensor.data[i] = orig - eps
        neg = fn()
        tensor.data[i] = orig
        num_grad[i] = (pos - neg) / (2.0 * eps)
    return num_grad


def max_abs_diff(a: Sequence[float], b: Sequence[float]) -> float:
    assert len(a) == len(b)
    return max((abs(x - y) for x, y in zip(a, b)), default=0.0)


def benchmark_strategies(
    num_layers: int = 16,
    batch_size: int = 8,
    d_model: int = 16,
    d_hidden: int = 32,
    num_classes: int = 8,
    seed: int = 2027,
) -> Dict[str, RunMetrics]:
    """在相同随机权重与批数据上运行三种策略并返回精确显存与 FLOPs 统计。"""
    model = DeepResidualMLP(num_layers, d_model, d_hidden, num_classes, seed=seed)
    rng = random.Random(seed + 1)
    x = Tensor.randn((batch_size, d_model), rng, scale=0.8, requires_grad=False)
    targets = [rng.randrange(num_classes) for _ in range(batch_size)]
    _, m_std = run_standard_step(model, x, targets)
    _, m_sqrt = run_sqrt_checkpoint_step(model, x, targets)
    _, m_full = run_full_recompute_step(model, x, targets)
    return {
        "standard": m_std,
        "sqrt_segment": m_sqrt,
        "full_recompute": m_full,
    }


if __name__ == "__main__":
    results = benchmark_strategies(num_layers=16)
    base_mem = results["standard"].peak_elements
    base_flops = results["standard"].total_flops
    print(f"{'Strategy':<16} {'PeakElem':>10} {'MemRatio':>9} {'FwdFLOPs':>10} {'RecompFLOPs':>12} {'BwdFLOPs':>10} {'ComputeX':>9}")
    for key in ("standard", "sqrt_segment", "full_recompute"):
        m = results[key]
        print(
            f"{m.strategy:<16} {m.peak_elements:>10d} {m.peak_elements / base_mem:>8.1%} "
            f"{m.forward_flops:>10d} {m.recompute_flops:>12d} {m.backward_flops:>10d} "
            f"{m.total_flops / base_flops:>8.3f}x"
        )
