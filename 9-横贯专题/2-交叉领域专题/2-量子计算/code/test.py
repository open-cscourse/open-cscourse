"""9.2.2 量子计算教学模拟器单元测试与正文幻灯片代码逐字一致性核验。"""

from __future__ import annotations

import glob
import math
import os
import re
import sys

from quantum_qml_sim import (
    estimate_circuit_fidelity,
    eval_folded_noisy_circuit,
    grover_search_probs,
    make_bell_phi_plus,
    parameter_shift_gradients,
    pqc_expectation_z0,
    route_cnots_on_linear_chain,
    sample_barren_plateau_variance,
    train_xor_vqc,
    two_qubit_concurrence,
    zne_richardson_extrapolate,
)

os.chdir(os.path.dirname(os.path.abspath(__file__)))
failures = 0


def report(name: str, ok: bool, detail: str = "") -> None:
    global failures
    status = "PASS" if ok else "FAIL"
    msg = f"{status} {name}" + (f" ({detail})" if detail else "")
    print(msg)
    if not ok:
        failures += 1


# 1. 贝尔纠缠态制备与不可分解性检验
bell = make_bell_phi_plus()
probs_bell = [abs(a) ** 2 for a in bell]
conc = two_qubit_concurrence(bell)
report(
    "bell_entanglement",
    abs(probs_bell[0] - 0.5) < 1e-12
    and abs(probs_bell[3] - 0.5) < 1e-12
    and probs_bell[1] < 1e-12
    and abs(conc - 1.0) < 1e-12,
    f"p00={probs_bell[0]:.4f}, p11={probs_bell[3]:.4f}, concurrence={conc:.4f}",
)

# 2. Grover 无结构搜索相长与相消干涉放大检验（n=4, N=16, 3 步放大至 96.13%）
p_init = grover_search_probs(4, marked_index=11, num_iters=0)
p_step3 = grover_search_probs(4, marked_index=11, num_iters=3)
report(
    "grover_interference",
    abs(p_init[11] - 1.0 / 16.0) < 1e-12
    and p_step3[11] > 0.96
    and abs(sum(p_step3) - 1.0) < 1e-12,
    f"init={p_init[11]:.4f}, iter3={p_step3[11]:.4f}",
)

# 3. 受限线性拓扑 SWAP 路由编译与保真度衰减核算
route_res = route_cnots_on_linear_chain(5, [(0, 4), (4, 1)])
fid_raw = estimate_circuit_fidelity(10, 2, depth_time_us=1.0, t2_coherence_us=100.0)
fid_routed = estimate_circuit_fidelity(
    10, route_res["physical_cnots"], depth_time_us=4.0, t2_coherence_us=100.0
)
report(
    "linear_chain_swap_routing",
    route_res["inserted_swaps"] == 6
    and route_res["physical_cnots"] == 20
    and fid_routed < fid_raw,
    f"swaps={route_res['inserted_swaps']}, phys_cnots={route_res['physical_cnots']}, "
    f"fid_drop={fid_raw:.4f}->{fid_routed:.4f}",
)

# 4. 参数移位求导法则与高阶中心有限差分机器精度一致性及异或 VQC 训练收敛
x_sample = [0.7, -1.2]
w_sample = [0.3, -0.5, 1.1, 0.4, -0.8, 0.2, 0.9, -0.6]
fn = lambda w: pqc_expectation_z0(x_sample, w, 2)
ps_grads = parameter_shift_gradients(fn, w_sample)
h = 1e-3
fd_grads = []
for i in range(len(w_sample)):
    wp1, wm1, wp2, wm2 = list(w_sample), list(w_sample), list(w_sample), list(w_sample)
    wp1[i] += h
    wm1[i] -= h
    wp2[i] += 2.0 * h
    wm2[i] -= 2.0 * h
    fd_grads.append((8.0 * (fn(wp1) - fn(wm1)) - (fn(wp2) - fn(wm2))) / (12.0 * h))
max_diff = max(abs(a - b) for a, b in zip(ps_grads, fd_grads))
xor_res = train_xor_vqc(steps=60, lr=0.35, seed=7)
report(
    "parameter_shift_and_vqc",
    max_diff < 1e-11 and xor_res["accuracy"] == 1.0 and xor_res["final_loss"] < 0.05,
    f"max_grad_diff={max_diff:.2e}, loss={xor_res['initial_loss']:.3f}->{xor_res['final_loss']:.4f}",
)

# 5. 贫瘠高原梯度方差随比特数 n 指数衰减实测
var_n2 = sample_barren_plateau_variance(n_qubits=2, n_layers=6, num_trials=80, seed=42)
var_n4 = sample_barren_plateau_variance(n_qubits=4, n_layers=6, num_trials=80, seed=42)
var_n6 = sample_barren_plateau_variance(n_qubits=6, n_layers=6, num_trials=80, seed=42)
report(
    "barren_plateau_scaling",
    var_n2 > 2.5 * var_n4 and var_n4 > 2.5 * var_n6,
    f"var(n=2)={var_n2:.5f}, var(n=4)={var_n4:.5f}, var(n=6)={var_n6:.5f}",
)

# 6. 退极化噪声门折叠与理查森零噪声外推（ZNE）偏差消除及方差放大核验
angles = [0.35, -0.50, 0.45, 0.25]
ideal_z = eval_folded_noisy_circuit(angles, p_depol=0.0, fold_factor=1)
raw_noisy_z = eval_folded_noisy_circuit(angles, p_depol=0.02, fold_factor=1)
zne_z, var_amp = zne_richardson_extrapolate(
    lambda k: eval_folded_noisy_circuit(angles, p_depol=0.02, fold_factor=k),
    fold_factors=(1, 3, 5),
)
raw_err = abs(raw_noisy_z - ideal_z)
zne_err = abs(zne_z - ideal_z)
report(
    "zne_gate_folding",
    zne_err < raw_err / 20.0 and abs(var_amp - 5.21875) < 1e-12,
    f"ideal={ideal_z:.5f}, noisy={raw_noisy_z:.5f}, zne={zne_z:.5f}, var_amp={var_amp:.4f}",
)

# 7. 正文与幻灯片多行 Python 代码块逐字一致性检查
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    blocks = re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S)
    bad = [blk.split("\n")[0] for blk in blocks if "\n" in blk and not any(blk in s for s in srcs)]
    report("verbatim_" + os.path.basename(md), len(bad) == 0, "; ".join(bad))

sys.exit(1 if failures else 0)
