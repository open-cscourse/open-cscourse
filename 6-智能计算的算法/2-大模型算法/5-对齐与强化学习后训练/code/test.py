"""验证 6.2.5 对齐与强化学习后训练配套代码与正文一致性：python3 test.py"""
import glob
import math
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import alignment_rl as arl

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. Bradley-Terry 成对偏好损失与 DPO 隐式奖励梯度方向及有限差分核验
loss_pos = arl.bradley_terry_loss(2.5, 0.5)
loss_neg = arl.bradley_terry_loss(-1.0, 1.5)
# DPO 初始错排情形：策略对劣选回答对数概率偏高
lp_w, lp_l = -4.2, -2.8
ref_w, ref_l = -4.0, -3.5
beta = 0.2
l0, gap0, w0 = arl.dpo_loss_and_implicit_gap(lp_w, lp_l, ref_w, ref_l, beta=beta)
h = 1e-6
fd_w = (arl.dpo_loss_and_implicit_gap(lp_w + h, lp_l, ref_w, ref_l, beta=beta)[0] - l0) / h
fd_l = (arl.dpo_loss_and_implicit_gap(lp_w, lp_l + h, ref_w, ref_l, beta=beta)[0] - l0) / h
ana_grad_w = -beta * w0
ana_grad_l = beta * w0
# 执行一步梯度下降应同时抬升优选对数概率、压低劣选对数概率并降低损失
lr = 0.5
lp_w_new = lp_w - lr * ana_grad_w
lp_l_new = lp_l - lr * ana_grad_l
l1, gap1, w1 = arl.dpo_loss_and_implicit_gap(lp_w_new, lp_l_new, ref_w, ref_l, beta=beta)
report(
    "bt_and_dpo_gradient",
    loss_pos < loss_neg
    and abs(fd_w - ana_grad_w) < 1e-5
    and abs(fd_l - ana_grad_l) < 1e-5
    and w0 > 0.5
    and lp_w_new > lp_w
    and lp_l_new < lp_l
    and gap1 > gap0
    and l1 < l0,
    f"gap:{gap0:.3f}->{gap1:.3f} w0={w0:.3f} grad_err={max(abs(fd_w - ana_grad_w), abs(fd_l - ana_grad_l)):.2e}",
)

# 2. 广义优势估计 GAE 在 lambda=0（一步时序差分）与 lambda=1（蒙特卡洛减基线）两个端点的精确等价性
rews = [0.0, 0.2, -0.1, 1.0]
vals = [0.4, 0.5, 0.3, 0.6]
gamma = 0.9
adv_td = arl.gae_advantages(rews, vals, gamma=gamma, lam=0.0)
adv_mc = arl.gae_advantages(rews, vals, gamma=gamma, lam=1.0)
ref_td0 = rews[0] + gamma * vals[1] - vals[0]
ref_mc0 = sum((gamma ** k) * rews[k] for k in range(len(rews))) - vals[0]
report(
    "gae_endpoints",
    abs(adv_td[0] - ref_td0) < 1e-12 and abs(adv_mc[0] - ref_mc0) < 1e-12,
    f"td0={adv_td[0]:.4f} mc0={adv_mc[0]:.4f}",
)

# 3. PPO 重要性比率上下界截断在正负优势下的非对称梯度阻断核验
eps = 0.2
lp_old = -1.0
# 正优势 A > 0：r > 1+eps 时阻断继续推高，r < 1-eps 时保留正梯度拉回
_, r_hi_pos, g_hi_pos = arl.ppo_clipped_objective(lp_old + math.log(1.35), lp_old, 2.0, eps)
_, r_lo_pos, g_lo_pos = arl.ppo_clipped_objective(lp_old + math.log(0.75), lp_old, 2.0, eps)
# 负优势 A < 0：r < 1-eps 时阻断过度打压，r > 1+eps 时保留负梯度压回
_, r_lo_neg, g_lo_neg = arl.ppo_clipped_objective(lp_old + math.log(0.70), lp_old, -2.0, eps)
_, r_hi_neg, g_hi_neg = arl.ppo_clipped_objective(lp_old + math.log(1.35), lp_old, -2.0, eps)
report(
    "ppo_clip_boundary",
    g_hi_pos == 0.0 and g_lo_pos > 0.0 and g_lo_neg == 0.0 and g_hi_neg < 0.0,
    f"A>0:(r={r_hi_pos:.2f}->g={g_hi_pos}, r={r_lo_pos:.2f}->g={g_lo_pos:.2f}) "
    f"A<0:(r={r_lo_neg:.2f}->g={g_lo_neg}, r={r_hi_neg:.2f}->g={g_hi_neg:.2f})",
)

# 4. GRPO 组内相对优势零均值单位方差性质、全错零方差组退化保护与零评论家显存节省核算
grp_adv = arl.grpo_group_advantages([1.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 1.0])
grp_mean = sum(grp_adv) / len(grp_adv)
grp_var = sum(a * a for a in grp_adv) / len(grp_adv)
grp_zero = arl.grpo_group_advantages([0.0, 0.0, 0.0, 0.0])
mem_ppo_7b = arl.rl_state_memory_gb(7, use_critic=True, use_neural_rm=True)
mem_grpo_7b = arl.rl_state_memory_gb(7, use_critic=False, use_neural_rm=False)
report(
    "grpo_and_memory_saving",
    abs(grp_mean) < 1e-12
    and abs(grp_var - 1.0) < 1e-6
    and all(a == 0.0 for a in grp_zero)
    and mem_ppo_7b == 252
    and mem_grpo_7b == 126,
    f"mean={grp_mean:.1e} var={grp_var:.4f} mem_7B:{mem_ppo_7b}GB->{mem_grpo_7b}GB",
)

# 5. 多轮智能体轨迹中环境观察词元掩码对损失与动作梯度的严格不变性验证
# 轨迹结构：[提示(0), 思考与工具调用(1,1), 工具返回报错文本(0,0), 修正回答(1)]
mask = [0, 1, 1, 0, 0, 1]
advs = [1.5] * 6
lps_a = [-3.1, -0.8, -1.2, -0.5, -0.9, -0.6]
lps_b = [-99.0, -0.8, -1.2, -500.0, -250.0, -0.6]  # 剧烈扰动所有环境/提示词元对数概率
loss_a = arl.agentic_masked_pg_loss(lps_a, mask, advs)
loss_b = arl.agentic_masked_pg_loss(lps_b, mask, advs)
expected_loss = -((-0.8 - 1.2 - 0.6) * 1.5) / 3.0
report(
    "agentic_observation_mask",
    abs(loss_a - loss_b) == 0.0 and abs(loss_a - expected_loss) < 1e-12,
    f"loss_a={loss_a:.4f} loss_b={loss_b:.4f}",
)

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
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
