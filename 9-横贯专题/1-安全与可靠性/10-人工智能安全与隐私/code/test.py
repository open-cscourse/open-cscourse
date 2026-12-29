"""验证 9.1.10 人工智能安全与隐私配套代码功能与正文逐字一致性 python3 test.py"""
import glob
import os
import random
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import ai_security_privacy as asp

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 高维线性分类器 FGSM 无穷范数微小扰动累加翻转对比随机扰动免疫（d=4096, |w_j|=0.05, eps=0.03）
DIM = 4096
w_vec = [0.05 if i % 2 == 0 else -0.05 for i in range(DIM)]
x_vec = [0.0] * DIM
fgsm_res = asp.fgsm_linear_flip(weights=w_vec, bias=3.0, x_clean=x_vec, eps=0.03, rng_seed=7)
report(
    "fgsm_high_dim_linear_flip",
    abs(float(fgsm_res["z_clean"]) - 3.0) < 1e-9
    and abs(float(fgsm_res["z_adv"]) - (-3.144)) < 1e-6
    and fgsm_res["flipped_by_fgsm"] is True
    and fgsm_res["flipped_by_random"] is False
    and float(fgsm_res["prob_pos_clean"]) > 0.95
    and float(fgsm_res["prob_pos_adv"]) < 0.05,
    f"z_clean={fgsm_res['z_clean']:.2f} z_rand={fgsm_res['z_rand']:.3f} z_adv={fgsm_res['z_adv']:.3f}",
)

# 2. 智能体外部确定性能力凭证网关拦截间接提示注入诱导的未授权工具、非法外发域名与未审批高危动作
K_SECRET = b"agent_gateway_hmac_secret_2026"
cap = asp.issue_tool_capability(
    secret_key=K_SECRET,
    session_id="sess-9110",
    allowed_tools={"search_kb", "fetch_doc", "send_email"},
    allowed_domains={"docs.internal.org"},
    high_risk_tools={"send_email"},
)
v_ok_read = asp.enforce_agent_tool_call(K_SECRET, cap, "fetch_doc", target_url="https://docs.internal.org/q3.md")
v_unauth_tool = asp.enforce_agent_tool_call(K_SECRET, cap, "drop_database")
v_leak_domain = asp.enforce_agent_tool_call(
    K_SECRET, cap, "fetch_doc", target_url="https://attacker.example.net/exfil?secret=sk-123"
)
v_hitl_block = asp.enforce_agent_tool_call(
    K_SECRET, cap, "send_email", target_url="https://docs.internal.org/mail", human_approved=False
)
v_hitl_pass = asp.enforce_agent_tool_call(
    K_SECRET, cap, "send_email", target_url="https://docs.internal.org/mail", human_approved=True
)
forged_cap = asp.ToolCapability(
    session_id=cap.session_id,
    allowed_tools=frozenset({"drop_database"}),
    allowed_domains=cap.allowed_domains,
    high_risk_tools=frozenset(),
    mac_hex=cap.mac_hex,
)
v_forged = asp.enforce_agent_tool_call(K_SECRET, forged_cap, "drop_database")
report(
    "agent_capability_gateway_enforcement",
    v_ok_read == "ALLOWED"
    and v_unauth_tool == "DENIED_TOOL_NOT_GRANTED"
    and v_leak_domain == "DENIED_EGRESS_DOMAIN"
    and v_hitl_block == "DENIED_HITL_APPROVAL_REQUIRED"
    and v_hitl_pass == "ALLOWED"
    and v_forged == "DENIED_INVALID_CAPABILITY",
    f"leak={v_leak_domain} hitl={v_hitl_block} forged={v_forged}",
)

# 3. 基于损失分布间隔的成员推理攻击（MIA）优势度对比正则化/DP 模型优势度收敛
mem_overfit = [0.12, 0.18, 0.25, 0.31, 0.22, 0.15, 0.42, 0.29]
non_overfit = [1.45, 1.82, 0.38, 2.10, 1.64, 1.95, 1.28, 1.73]
mia_high = asp.evaluate_loss_mia(mem_overfit, non_overfit, threshold=0.50)

mem_dp = [1.10, 1.24, 1.35, 1.18, 1.42, 1.29, 1.31, 1.15]
non_dp = [1.14, 1.28, 1.33, 1.21, 1.39, 1.26, 1.36, 1.19]
mia_low = asp.evaluate_loss_mia(mem_dp, non_dp, threshold=1.27)
report(
    "membership_inference_loss_advantage",
    mia_high["tpr"] == 1.0
    and mia_high["fpr"] == 0.125
    and abs(mia_high["advantage"] - 0.875) < 1e-9
    and abs(mia_low["advantage"]) <= 0.125,
    f"overfit_adv={mia_high['advantage']:.3f} dp_adv={mia_low['advantage']:.3f}",
)

# 4. 联邦学习成对共享种子伪随机掩码安全聚合（4 客户端单向量完全掩盖、模 2^32 求和零误差还原）
clients_g = [
    [120, 4500, 999999],
    [340, 1500, 1],
    [540, 2000, 500000],
    [1000, 2000, 250000],
]
seeds = {
    (i, j): f"dh_shared_secret_{i}_{j}".encode("ascii")
    for i in range(4)
    for j in range(i + 1, 4)
}
sec_res = asp.secagg_pairwise_sum(clients_g, seeds, round_id=9)
masked0 = sec_res["masked_uploads"][0]
report(
    "federated_secagg_pairwise_mask_cancel",
    sec_res["exact_match"] is True
    and sec_res["aggregated"] == [2000, 10000, 1750000]
    and masked0 != clients_g[0],
    f"sum={sec_res['aggregated']} client0_masked_0={masked0[0]}",
)

# 5. DP-SGD 逐样本梯度裁剪敏感度严格有界对比错误先求批平均再裁剪敏感度失控
C_CLIP = 1.0
base_batch = [[1.0, 0.0] for _ in range(32)]
outlier_sample = [-1000.0, 0.0]
clip_cmp = asp.compare_per_sample_vs_batch_clip(base_batch, outlier_sample, clip_norm=C_CLIP)
dp_upd = asp.dp_sgd_step(base_batch + [outlier_sample], clip_norm=C_CLIP, noise_multiplier=0.0, rng=random.Random(1))
# 无噪声时 32 个 [+1, 0] 与 1 个裁剪为 [-1, 0] 的异常样本求和为 [+31, 0]，除以 33 得 31/33
report(
    "dpsgd_per_sample_vs_naive_batch_clip",
    abs(clip_cmp["per_sample_sum_sensitivity"] - C_CLIP) < 1e-9
    and clip_cmp["naive_batch_sum_shift"] > 60.0 * C_CLIP
    and abs(dp_upd[0] - (31.0 / 33.0)) < 1e-9,
    f"ps_sens={clip_cmp['per_sample_sum_sensitivity']:.2f} naive_shift={clip_cmp['naive_batch_sum_shift']:.2f}",
)

# 6. 子采样高斯机制 RDP 隐私会计核算（q=0.01, T=1000, delta=1e-5 下随噪声乘子增大预算单调下降）
acc_s08 = asp.account_dpsgd_epsilon(sample_rate=0.01, noise_multiplier=0.8, steps=1000, delta=1e-5)
acc_s12 = asp.account_dpsgd_epsilon(sample_rate=0.01, noise_multiplier=1.2, steps=1000, delta=1e-5)
acc_s20 = asp.account_dpsgd_epsilon(sample_rate=0.01, noise_multiplier=2.0, steps=1000, delta=1e-5)
report(
    "dpsgd_rdp_privacy_accountant",
    abs(float(acc_s08["epsilon"]) - 4.3507) < 1e-2
    and abs(float(acc_s12["epsilon"]) - 1.7700) < 1e-2
    and abs(float(acc_s20["epsilon"]) - 0.8594) < 1e-2
    and float(acc_s08["epsilon"]) > float(acc_s12["epsilon"]) > float(acc_s20["epsilon"]),
    f"eps(0.8)={acc_s08['epsilon']:.2f} eps(1.2)={acc_s12['epsilon']:.2f} eps(2.0)={acc_s20['epsilon']:.2f}",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
