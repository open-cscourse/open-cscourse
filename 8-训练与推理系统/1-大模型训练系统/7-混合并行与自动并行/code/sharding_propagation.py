"""GSPMD / DTensor 风格的张量切分标注传播与重排布通信代价推导器（Python 3 标准库）。"""

from dataclasses import dataclass
from typing import List, Tuple


@dataclass(frozen=True)
class DeviceMesh:
    axis_names: Tuple[str, ...]
    shape: Tuple[int, ...]


@dataclass(frozen=True)
class Placement:
    kind: str  # "R" 表示 Replicated（全量复制），"S" 表示 Shard（按指定张量维切分）
    dim: int = -1


def Replicated() -> Placement:
    return Placement("R", -1)


def Shard(dim: int) -> Placement:
    return Placement("S", dim)


@dataclass(frozen=True)
class ShardedTensorSpec:
    shape: Tuple[int, int]
    placements: Tuple[Placement, ...]  # 与 DeviceMesh 的每个轴一一对应

    def local_bytes(self, mesh: DeviceMesh, elem_bytes: int = 2) -> int:
        total = self.shape[0] * self.shape[1] * elem_bytes
        for axis_size, p in zip(mesh.shape, self.placements):
            if p.kind == "S":
                total //= axis_size
        return total


def propagate_elementwise(
    inp: ShardedTensorSpec,
) -> Tuple[ShardedTensorSpec, List[str], int]:
    """逐元素算子（如 GeLU）保持输入张量的切分标注不变，无需任何跨设备通信。"""
    return inp, [], 0


def propagate_matmul(
    lhs: ShardedTensorSpec,
    rhs: ShardedTensorSpec,
    mesh: DeviceMesh,
    elem_bytes: int = 2,
) -> Tuple[ShardedTensorSpec, List[str], int]:
    """沿二维设备网格传播矩阵乘法 [M, K] x [K, N] -> [M, N] 的切分并插入最小重排布通信。"""
    m_dim, k_dim = lhs.shape
    k_rhs, n_dim = rhs.shape
    assert k_dim == k_rhs
    out_placements: List[Placement] = []
    collectives: List[str] = []
    comm_bytes = 0

    m_sharded_factor = 1
    for sz, lp in zip(mesh.shape, lhs.placements):
        if lp == Shard(0):
            m_sharded_factor *= sz

    for axis_idx, (axis_name, axis_size) in enumerate(
        zip(mesh.axis_names, mesh.shape)
    ):
        lp = lhs.placements[axis_idx]
        rp = rhs.placements[axis_idx]

        if lp == Replicated() and rp == Replicated():
            out_placements.append(Replicated())
        elif lp == Shard(0) and rp == Replicated():
            out_placements.append(Shard(0))
        elif lp == Replicated() and rp == Shard(1):
            out_placements.append(Shard(1))
        elif lp == Shard(1) and rp == Shard(0):
            # 收缩维 K 在两侧同步切分（行并行）：输出产生局部和，插入 AllReduce
            out_placements.append(Replicated())
            local_out_bytes = (m_dim * n_dim * elem_bytes) // m_sharded_factor
            ring_bytes = int(2 * (axis_size - 1) / axis_size * local_out_bytes)
            collectives.append(f"AllReduce(axis={axis_name})")
            comm_bytes += ring_bytes
        else:
            # 收缩维布局不匹配（如左操作数沿 K 切分而右操作数沿 N 切分）：先 AllGather 左操作数
            local_lhs_full_k = (m_dim * k_dim * elem_bytes) // m_sharded_factor
            reshard_bytes = int(((axis_size - 1) / axis_size) * local_lhs_full_k)
            collectives.append(f"AllGather_Reshard(axis={axis_name})")
            comm_bytes += reshard_bytes
            out_placements.append(Shard(1) if rp == Shard(1) else Replicated())

    out_spec = ShardedTensorSpec((m_dim, n_dim), tuple(out_placements))
    return out_spec, collectives, comm_bytes


def trace_two_layer_mlp(
    mesh: DeviceMesh,
    x_spec: ShardedTensorSpec,
    w1_spec: ShardedTensorSpec,
    w2_spec: ShardedTensorSpec,
) -> Tuple[ShardedTensorSpec, List[str], int]:
    """给定输入 x 与权重 w1, w2 的稀疏标注，自动推导两层前馈网络的中间切分与总通信量。"""
    h1, comm1, bytes1 = propagate_matmul(x_spec, w1_spec, mesh)
    h2, comm2, bytes2 = propagate_elementwise(h1)
    out, comm3, bytes3 = propagate_matmul(h2, w2_spec, mesh)
    return out, comm1 + comm2 + comm3, bytes1 + bytes2 + bytes3
