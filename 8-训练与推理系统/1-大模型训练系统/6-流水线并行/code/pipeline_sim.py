"""离散拍级流水线并行调度与多阶段反向梯度等价性模拟器（仅依赖 Python 标准库）。"""

from dataclasses import dataclass
import math
import random


@dataclass
class SimMetrics:
    makespan: int
    busy_ticks: int
    bubble_rate: float
    peak_activations: list[int]
    p2p_sends: int
    timeline: list[list[tuple[int, int, str, int, int]]]


def build_naive_ops(
    p: int, t_f: int = 1, t_b: int = 2
) -> list[list[tuple[str, int, int, int]]]:
    """朴素按层切分：整批不切微批次（等价于 m = 1）。"""
    return [[("F", 0, 0, t_f), ("B", 0, 0, t_b)] for _ in range(p)]


def build_gpipe_ops(
    p: int, m: int, t_f: int = 1, t_b: int = 2
) -> list[list[tuple[str, int, int, int]]]:
    """GPipe（AFAB）：先完成全部 m 个前向，再执行全部 m 个反向。"""
    ops: list[list[tuple[str, int, int, int]]] = []
    for _ in range(p):
        fwds = [("F", mb, 0, t_f) for mb in range(m)]
        bwds = [("B", mb, 0, t_b) for mb in range(m)]
        ops.append(fwds + bwds)
    return ops


def build_1f1b_ops(
    p: int, m: int, t_f: int = 1, t_b: int = 2
) -> list[list[tuple[str, int, int, int]]]:
    """同步 1F1B：预热 p-1-s 拍前向，稳态一前一反，最后排空。"""
    ops: list[list[tuple[str, int, int, int]]] = []
    for s in range(p):
        w = min(p - 1 - s, m)
        seq = [("F", fi, 0, t_f) for fi in range(w)]
        for bi, fi in enumerate(range(w, m)):
            seq.extend([("F", fi, 0, t_f), ("B", bi, 0, t_b)])
        seq.extend([("B", bi, 0, t_b) for bi in range(m - w, m)])
        ops.append(seq)
    return ops


def build_interleaved_1f1b_ops(
    p: int, v: int, m: int, t_f: int = 1, t_b: int = 2
) -> list[list[tuple[str, int, int, int]]]:
    """交错式 1F1B：每卡持有 v 个不相邻虚拟阶段，要求 m 为 p 的整数倍。"""
    if m % p != 0:
        raise ValueError("Interleaved 1F1B requires m % p == 0")
    fwds: list[tuple[str, int, int, int]] = []
    bwds: list[tuple[str, int, int, int]] = []
    for wave in range(m // p):
        base = wave * p
        for c in range(v):
            for mb in range(base, base + p):
                fwds.append(("F", mb, c, t_f))
        for c in range(v - 1, -1, -1):
            for mb in range(base, base + p):
                bwds.append(("B", mb, c, t_b))

    ops: list[list[tuple[str, int, int, int]]] = []
    for s in range(p):
        warmup = min((p - 1 - s) * 2 + (v - 1) * p, m * v)
        seq = list(fwds[:warmup])
        bi = 0
        for fi in range(warmup, m * v):
            seq.append(fwds[fi])
            seq.append(bwds[bi])
            bi += 1
        seq.extend(bwds[bi:])
        ops.append(seq)
    return ops


def build_zb_h1_ops(
    p: int, m: int, t_f: int = 1, t_b_act: int = 1, t_w: int = 1
) -> list[list[tuple[str, int, int, int]]]:
    """零气泡 ZB-H1：反向拆为激活梯度 B 与权重梯度 W，峰值激活不超过 p。"""
    if m < p:
        raise ValueError("ZB-H1 requires m >= p")
    ops: list[list[tuple[str, int, int, int]]] = []
    for s in range(p):
        seq: list[tuple[str, int, int, int]] = []
        fi, bi, wi = 0, 0, 0
        for _ in range(p - 1 - s):
            seq.append(("F", fi, 0, t_f))
            fi += 1
        for _ in range(s + 1):
            seq.append(("F", fi, 0, t_f))
            fi += 1
            seq.append(("B", bi, 0, t_b_act))
            bi += 1
        for _ in range(m - p):
            seq.append(("W", wi, 0, t_w))
            wi += 1
            seq.append(("F", fi, 0, t_f))
            fi += 1
            seq.append(("B", bi, 0, t_b_act))
            bi += 1
        while bi < m:
            seq.append(("W", wi, 0, t_w))
            wi += 1
            seq.append(("B", bi, 0, t_b_act))
            bi += 1
        while wi < m:
            seq.append(("W", wi, 0, t_w))
            wi += 1
        ops.append(seq)
    return ops


def simulate_schedule(
    ops_per_stage: list[list[tuple[str, int, int, int]]],
    p: int,
    v: int = 1,
    split_bw: bool = False,
) -> SimMetrics:
    """按跨阶段数据依赖推进离散拍钟，统计总拍数、气泡率、峰值激活与通信数。"""
    idx = [0] * p
    stage_free = [0] * p
    inflight = [0] * p
    peak = [0] * p
    done: dict[tuple[int, str, int, int], int] = {}
    timeline: list[list[tuple[int, int, str, int, int]]] = [[] for _ in range(p)]
    p2p_sends = 0
    total_ops = sum(len(s) for s in ops_per_stage)

    while len(done) < total_ops:
        progressed = False
        for s in range(p):
            if idx[s] >= len(ops_per_stage[s]):
                continue
            kind, mb, chunk, dur = ops_per_stage[s][idx[s]]
            vs = chunk * p + s
            deps: list[tuple[int, str, int, int]] = []
            if kind == "F" and vs > 0:
                prev_vs = vs - 1
                deps.append((prev_vs % p, "F", mb, prev_vs // p))
            elif kind == "B":
                deps.append((s, "F", mb, chunk))
                if vs < p * v - 1:
                    next_vs = vs + 1
                    deps.append((next_vs % p, "B", mb, next_vs // p))
            elif kind == "W":
                deps.append((s, "B", mb, chunk))

            if all(d in done for d in deps):
                start = max([stage_free[s]] + [done[d] for d in deps])
                end = start + dur
                stage_free[s] = end
                done[(s, kind, mb, chunk)] = end
                timeline[s].append((start, end, kind, mb, chunk))

                if kind == "F":
                    inflight[s] += 1
                    peak[s] = max(peak[s], inflight[s])
                    if vs < p * v - 1 and (vs + 1) % p != s:
                        p2p_sends += 1
                elif kind == "B":
                    if not split_bw:
                        inflight[s] -= 1
                    if vs > 0 and (vs - 1) % p != s:
                        p2p_sends += 1
                elif kind == "W":
                    inflight[s] -= 1

                idx[s] += 1
                progressed = True
        if not progressed:
            raise RuntimeError("Schedule deadlocked due to unmet dependencies")

    makespan = max(stage_free)
    busy_ticks = sum(op[3] for stage_ops in ops_per_stage for op in stage_ops)
    total_capacity = p * makespan
    bubble_rate = (total_capacity - busy_ticks) / total_capacity
    return SimMetrics(
        makespan=makespan,
        busy_ticks=busy_ticks,
        bubble_rate=bubble_rate,
        peak_activations=peak,
        p2p_sends=p2p_sends,
        timeline=timeline,
    )


def _matmul(a: list[list[float]], b: list[list[float]]) -> list[list[float]]:
    rows, mid, cols = len(a), len(b), len(b[0])
    out = [[0.0] * cols for _ in range(rows)]
    for i in range(rows):
        for k in range(mid):
            aik = a[i][k]
            for j in range(cols):
                out[i][j] += aik * b[k][j]
    return out


def _transpose(a: list[list[float]]) -> list[list[float]]:
    return [[a[r][c] for r in range(len(a))] for c in range(len(a[0]))]


def _tanh_fwd(z: list[list[float]]) -> list[list[float]]:
    return [[math.tanh(val) for val in row] for row in z]


def _tanh_bwd(
    grad_out: list[list[float]], act_out: list[list[float]]
) -> list[list[float]]:
    return [
        [g * (1.0 - y * y) for g, y in zip(g_row, y_row)]
        for g_row, y_row in zip(grad_out, act_out)
    ]


def make_demo_weights(
    num_layers: int, dim: int = 4, seed: int = 42
) -> list[list[list[float]]]:
    rng = random.Random(seed)
    scale = 1.0 / math.sqrt(dim)
    return [
        [[rng.uniform(-scale, scale) for _ in range(dim)] for _ in range(dim)]
        for _ in range(num_layers)
    ]


def make_demo_dataset(
    batch_size: int, dim: int = 4, seed: int = 7
) -> tuple[list[list[float]], list[list[float]]]:
    rng = random.Random(seed)
    xs = [[rng.uniform(-1.0, 1.0) for _ in range(dim)] for _ in range(batch_size)]
    ys = [[rng.uniform(-1.0, 1.0) for _ in range(dim)] for _ in range(batch_size)]
    return xs, ys


def reference_single_device_grads(
    weights: list[list[list[float]]],
    xs: list[list[float]],
    ys: list[list[float]],
) -> tuple[float, list[list[list[float]]]]:
    """单设备整批前向与反向传播基准：L = 1/(2*N) * sum((out - y)^2)。"""
    n_samples = len(xs)
    n_layers = len(weights)
    inputs: list[list[list[float]]] = []
    outputs: list[list[list[float]]] = []
    h = xs
    for w in weights:
        inputs.append(h)
        h = _tanh_fwd(_matmul(h, w))
        outputs.append(h)

    loss = 0.0
    grad_h = [[0.0] * len(ys[0]) for _ in range(n_samples)]
    for i in range(n_samples):
        for j in range(len(ys[0])):
            diff = h[i][j] - ys[i][j]
            loss += 0.5 * diff * diff / n_samples
            grad_h[i][j] = diff / n_samples

    grads: list[list[list[float]]] = [
        [[0.0] * len(weights[0][0]) for _ in range(len(weights[0]))]
        for _ in range(n_layers)
    ]
    for layer in range(n_layers - 1, -1, -1):
        dz = _tanh_bwd(grad_h, outputs[layer])
        grads[layer] = _matmul(_transpose(inputs[layer]), dz)
        grad_h = _matmul(dz, _transpose(weights[layer]))
    return loss, grads


def execute_pipeline_gradients(
    ops_per_stage: list[list[tuple[str, int, int, int]]],
    weights: list[list[list[float]]],
    xs: list[list[float]],
    ys: list[list[float]],
    p: int,
    m: int,
    v: int = 1,
    split_bw: bool = False,
) -> tuple[float, list[list[list[float]]]]:
    """严格按流水线调度时间线执行分阶段前向/反向并即时释放激活，校验梯度等价。"""
    n_samples = len(xs)
    if n_samples % m != 0:
        raise ValueError("batch_size must be divisible by m")
    mb_size = n_samples // m
    n_layers = len(weights)
    if n_layers != p * v:
        raise ValueError("Requires one layer per virtual stage (n_layers == p * v)")

    metrics = simulate_schedule(ops_per_stage, p=p, v=v, split_bw=split_bw)
    events: list[tuple[int, int, str, int, int]] = []
    for s in range(p):
        for start, _end, kind, mb, chunk in metrics.timeline[s]:
            events.append((start, s, kind, mb, chunk))
    events.sort(key=lambda e: (e[0], e[1]))

    dim = len(weights[0])
    grads = [[[0.0] * dim for _ in range(dim)] for _ in range(n_layers)]
    # 模拟阶段本地显存池与点对点收发缓冲区
    act_cache: list[dict[tuple[int, int], tuple[list[list[float]], list[list[float]]]]] = [
        {} for _ in range(p)
    ]
    dz_cache: list[dict[tuple[int, int], list[list[float]]]] = [{} for _ in range(p)]
    fwd_wire: dict[tuple[int, int], list[list[float]]] = {}
    bwd_wire: dict[tuple[int, int], list[list[float]]] = {}
    total_loss = 0.0

    for _start, s, kind, mb, chunk in events:
        vs = chunk * p + s
        w = weights[vs]
        if kind == "F":
            if vs == 0:
                h_in = xs[mb * mb_size : (mb + 1) * mb_size]
            else:
                h_in = fwd_wire.pop((vs, mb))
            h_out = _tanh_fwd(_matmul(h_in, w))
            act_cache[s][(mb, chunk)] = (h_in, h_out)
            if vs < p * v - 1:
                fwd_wire[(vs + 1, mb)] = h_out
        elif kind == "B":
            h_in, h_out = act_cache[s][(mb, chunk)]
            if vs == p * v - 1:
                y_mb = ys[mb * mb_size : (mb + 1) * mb_size]
                grad_out = [[0.0] * dim for _ in range(mb_size)]
                for i in range(mb_size):
                    for j in range(dim):
                        diff = h_out[i][j] - y_mb[i][j]
                        total_loss += 0.5 * diff * diff / n_samples
                        grad_out[i][j] = diff / n_samples
            else:
                grad_out = bwd_wire.pop((vs, mb))

            dz = _tanh_bwd(grad_out, h_out)
            grad_in = _matmul(dz, _transpose(w))
            if vs > 0:
                bwd_wire[(vs - 1, mb)] = grad_in

            if not split_bw:
                dw = _matmul(_transpose(h_in), dz)
                for r in range(dim):
                    for c in range(dim):
                        grads[vs][r][c] += dw[r][c]
                # 反向结束当场释放该微批次在此阶段的激活缓存
                del act_cache[s][(mb, chunk)]
            else:
                # 零气泡模式：B 先行向前回传激活梯度，保留输入激活供延迟的 W 使用
                dz_cache[s][(mb, chunk)] = dz
        elif kind == "W":
            h_in, _h_out = act_cache[s].pop((mb, chunk))
            dz = dz_cache[s].pop((mb, chunk))
            dw = _matmul(_transpose(h_in), dz)
            for r in range(dim):
                for c in range(dim):
                    grads[vs][r][c] += dw[r][c]

    for s in range(p):
        if act_cache[s] or dz_cache[s]:
            raise RuntimeError(f"Stage {s} leaked unfreed activations")
    return total_loss, grads
