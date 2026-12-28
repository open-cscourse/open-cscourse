"""验证 4.3.10 拜占庭容错与区块链配套代码与正文及幻灯片一致性（运行命令为 python3 test.py）。"""

import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import bft_blockchain as bb

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 拜占庭容错 3f + 1 法定人数交集下界与 PBFT 双面发包防分叉验证
q_unsafe = bb.bft_quorum_intersection(n_nodes=3, f_faulty=1)
q_safe = bb.bft_quorum_intersection(n_nodes=4, f_faulty=1)

# 场景 A 诚实主节点 0 广播同一摘要，3 号拜占庭备份节点恶意发送冲突选票，全体诚实节点仍一致提交
normal_res = bb.simulate_pbft_round(
    n_nodes=4,
    f_faulty=1,
    pre_prepare_plan={0: "pay_bob_10", 1: "pay_bob_10", 2: "pay_bob_10"},
    byzantine_ids=[3],
)
# 场景 B 0 号拜占庭主节点双面发包，向 1 号发 fork_A、向 2 号发 fork_B、对 3 号静默，两侧均无法凑满 3 票
equiv_split = bb.simulate_pbft_round(
    n_nodes=4,
    f_faulty=1,
    pre_prepare_plan={1: "fork_A", 2: "fork_B", 3: None},
    byzantine_ids=[0],
)
# 场景 C 0 号拜占庭主节点向 1 号与 3 号发 fork_A、向 2 号发 fork_B，绝不出现两个摘要同时提交的脑裂
equiv_skew = bb.simulate_pbft_round(
    n_nodes=4,
    f_faulty=1,
    pre_prepare_plan={1: "fork_A", 2: "fork_B", 3: "fork_A"},
    byzantine_ids=[0],
)
report(
    "bft_quorum_and_pbft_safety",
    (not q_unsafe["is_safe"] and q_unsafe["guaranteed_honest"] == 0)
    and (q_safe["is_safe"] and q_safe["quorum_size"] == 3 and q_safe["guaranteed_honest"] == 1)
    and normal_res["client_confirmed"] == "pay_bob_10"
    and (not normal_res["split_brain"])
    and equiv_split["need_view_change"]
    and (not equiv_split["split_brain"])
    and (not equiv_skew["split_brain"]),
    f"N3_honest={q_unsafe['guaranteed_honest']} N4_honest={q_safe['guaranteed_honest']} "
    f"normal={normal_res['client_confirmed']} equiv_vc={equiv_split['need_view_change']}",
)

# 2. 默克尔树 1024 笔交易的对数级轻节点 SPV 审计证明与篡改拦截验证
tx_list = [f"tx_{i:04d}" for i in range(1024)]
m_root, m_proof = bb.compute_merkle_root_and_proof(tx_list, target_idx=317)
valid_spv = bb.verify_spv_merkle_proof("tx_0317", m_proof, m_root)
tampered_spv = bb.verify_spv_merkle_proof("tx_0317_forged", m_proof, m_root)
report(
    "merkle_spv_inclusion_proof",
    len(m_proof) == 10 and valid_spv and (not tampered_spv),
    f"tx_count={len(tx_list)} proof_hashes={len(m_proof)} valid={valid_spv} forged={tampered_spv}",
)

# 3. UTXO 双花拦截、并发分叉累计工作量收敛与中本聪泊松追赶概率验证
chain = bb.UTXOBlockchain(genesis_owner="Alice", genesis_amount=50)
tx_to_bob = {
    "txid": "tx_bob",
    "inputs": [(("genesis", 0), "Alice")],
    "outputs": [("Bob", 49)],
}
tx_double_spend_to_mallory = {
    "txid": "tx_mallory",
    "inputs": [(("genesis", 0), "Alice")],
    "outputs": [("Mallory", 49)],
}
ok_1a, blk_1a = chain.mine_and_append("GENESIS", [tx_to_bob], leading_zeros=2)
# 在同一条分支后继续重复花费已被消费的创世 UTXO 必被直接拒绝
ok_dup, err_dup = chain.mine_and_append(blk_1a, [tx_double_spend_to_mallory], leading_zeros=2)
# 攻击者从 GENESIS 另起分叉打包冲突交易形成等高竞争分支 blk_1b
ok_1b, blk_1b = chain.mine_and_append("GENESIS", [tx_double_spend_to_mallory], leading_zeros=2)
# 诚实矿工在 blk_1b 还是 blk_1a 上继续延伸将决定累计工作量胜出方；此处在 blk_1b 延伸两块逆转或 blk_1a 延伸胜出
tx_bob_to_carol = {
    "txid": "tx_carol",
    "inputs": [(("tx_bob", 0), "Bob")],
    "outputs": [("Carol", 30), ("Bob", 18)],
}
ok_2a, blk_2a = chain.mine_and_append(blk_1a, [tx_bob_to_carol], leading_zeros=2)
utxos_now = chain.canonical_utxos()

p_q10_z6 = bb.nakamoto_catchup_prob(0.10, 6)
p_q30_z6 = bb.nakamoto_catchup_prob(0.30, 6)
p_q30_z24 = bb.nakamoto_catchup_prob(0.30, 24)
report(
    "utxo_fork_resolution_and_nakamoto_prob",
    ok_1a
    and (not ok_dup and err_dup == "DOUBLE_SPEND_OR_MISSING_UTXO")
    and ok_1b
    and ok_2a
    and chain.head == blk_2a
    and ("tx_carol", 0) in utxos_now
    and ("tx_mallory", 0) not in utxos_now
    and abs(p_q10_z6 - 0.0002428) < 1e-6
    and abs(p_q30_z6 - 0.1321110) < 1e-5
    and p_q30_z24 < 0.001,
    f"dup_err={err_dup} head_height={chain.blocks[chain.head]['height']} "
    f"P(q=0.1,z=6)={p_q10_z6:.6f} P(q=0.3,z=24)={p_q30_z24:.6f}",
)

# 4. 确定性智能合约燃气计量正常提交与死循环 Out-of-Gas 原子状态回滚验证
vm = bb.DeterministicContractVM({"Alice": 20000, "Validator": 0})
normal_prog = [("SSTORE", "counter", 1), ("STEP", None)]
st_ok, gas_ok = vm.execute_metered_tx(
    sender="Alice", proposer="Validator", contract="App", program=normal_prog, gas_limit=8000
)
# 恶意合约先改写状态 counter=999 再跳回下标 1 构成死循环，触发燃气耗尽后 counter 必须回滚为 1
loop_prog = [("SSTORE", "counter", 999), ("STEP", 1)]
st_oog, gas_oog = vm.execute_metered_tx(
    sender="Alice", proposer="Validator", contract="App", program=loop_prog, gas_limit=6000
)
report(
    "evm_gas_metering_and_atomic_rollback",
    st_ok == "SUCCESS"
    and gas_ok == 5003
    and st_oog == "OUT_OF_GAS_ROLLED_BACK"
    and gas_oog == 6000
    and vm.storage["App"]["counter"] == 1
    and vm.balances["Alice"] == 20000 - 5003 - 6000
    and vm.balances["Validator"] == 5003 + 6000,
    f"ok_gas={gas_ok} oog={st_oog} storage_counter={vm.storage['App']['counter']} "
    f"validator_fee={vm.balances['Validator']}",
)

# 5. 智能合约重入漏洞抽干资金与检查生效交互（Checks-Effects-Interactions）防护验证
def reentrant_hook(vault_obj):
    if vault_obj.vault_cash >= 100:
        vault_obj.withdraw("Attacker", attacker_hook=reentrant_hook)


vuln_vault = bb.ReentrancyVaultSim({"HonestUser": 200, "Attacker": 100}, safe_mode=False)
vuln_vault.withdraw("Attacker", attacker_hook=reentrant_hook)

safe_vault = bb.ReentrancyVaultSim({"HonestUser": 200, "Attacker": 100}, safe_mode=True)
safe_vault.withdraw("Attacker", attacker_hook=reentrant_hook)
report(
    "smart_contract_reentrancy_defense",
    vuln_vault.payouts["Attacker"] == 300
    and vuln_vault.vault_cash == 0
    and safe_vault.payouts["Attacker"] == 100
    and safe_vault.vault_cash == 200
    and safe_vault.deposits["HonestUser"] == 200,
    f"vuln_drained={vuln_vault.payouts['Attacker']} safe_payout={safe_vault.payouts['Attacker']} "
    f"safe_remaining={safe_vault.vault_cash}",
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
