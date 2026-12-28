"""4.3.10 拜占庭容错与区块链教学示意代码（纯 Python 标准库实现）。

涵盖三组核心分布式系统机制
1. 拜占庭法定人数交集下界核验与 PBFT 三阶段共识仿真（含主节点或备份节点双面发包攻击防御）
2. 默克尔树轻节点包含性证明、UTXO 双花拦截、累计工作量最长链分叉收敛与中本聪追赶概率计算
3. 确定性智能合约燃气（Gas）计量执行、燃气耗尽原子回滚与重入漏洞对比检查生效交互防护模式
"""

import hashlib
import math


def sha256_hex(text):
    """计算字符串输入的 SHA-256 十六进制摘要。"""
    return hashlib.sha256(text.encode("utf-8")).hexdigest()


# ==============================================================================
# 1. 拜占庭容错法定人数下界与 PBFT 三阶段协议仿真
# ==============================================================================


def bft_quorum_intersection(n_nodes, f_faulty):
    """计算最多容忍 f_faulty 个拜占庭节点时的最大活性法定人数、最小交集与诚实交集下界。"""
    quorum_size = n_nodes - f_faulty
    min_intersection = 2 * quorum_size - n_nodes
    guaranteed_honest = min_intersection - f_faulty
    return {
        "quorum_size": quorum_size,
        "min_intersection": min_intersection,
        "guaranteed_honest": guaranteed_honest,
        "is_safe": n_nodes >= 3 * f_faulty + 1 and guaranteed_honest >= 1,
    }


def simulate_pbft_round(n_nodes, f_faulty, pre_prepare_plan, byzantine_ids):
    """仿真单视图单序号 PBFT 三阶段流程，检验双面发包攻击下能否杜绝分叉提交。"""
    byz_set = set(byzantine_ids)
    honest_ids = [i for i in range(n_nodes) if i not in byz_set]
    quorum = 2 * f_faulty + 1

    # 第一阶段 PRE-PREPARE，主节点 0 按计划向各副本投递摘要（拜占庭主节点可向不同副本发不同摘要）
    accepted_pre = {}
    for r in honest_ids:
        if r in pre_prepare_plan and pre_prepare_plan[r] is not None:
            accepted_pre[r] = pre_prepare_plan[r]

    # 第二阶段 PREPARE，诚实副本仅为自身首次接受的唯一摘要广播选票，拜占庭副本可同时为所有候选摘要投票
    candidate_digests = sorted({d for d in pre_prepare_plan.values() if d is not None} | {"evil_digest"})
    prepared_at = {}
    for r in honest_ids:
        my_digest = accepted_pre.get(r)
        if my_digest is None:
            continue
        votes = sum(1 for h in honest_ids if accepted_pre.get(h) == my_digest) + len(byz_set)
        if votes >= quorum:
            prepared_at[r] = my_digest

    # 第三阶段 COMMIT，仅进入 prepared 状态的诚实副本广播提交票，收满 2f + 1 票方可执行提交
    committed_at = {}
    for r in honest_ids:
        p_digest = prepared_at.get(r)
        if p_digest is None:
            continue
        commit_votes = sum(1 for h in honest_ids if prepared_at.get(h) == p_digest) + len(byz_set)
        if commit_votes >= quorum:
            committed_at[r] = p_digest

    unique_commits = set(committed_at.values())
    client_confirmed = None
    for d in candidate_digests:
        if sum(1 for v in committed_at.values() if v == d) >= f_faulty + 1:
            client_confirmed = d

    return {
        "prepared_at": prepared_at,
        "committed_at": committed_at,
        "split_brain": len(unique_commits) > 1,
        "client_confirmed": client_confirmed,
        "need_view_change": client_confirmed is None,
    }


# ==============================================================================
# 2. 默克尔树轻节点验证、UTXO 区块链分叉收敛与中本聪追赶概率
# ==============================================================================


def compute_merkle_root_and_proof(tx_ids, target_idx):
    """为交易哈希列表生成默克尔树根与指定下标交易的 O(log M) 审计路径证明。"""
    level = [sha256_hex("leaf:" + tx) for tx in tx_ids]
    proof = []
    idx = target_idx
    while len(level) > 1:
        if len(level) % 2 == 1:
            level.append(level[-1])
        sibling_idx = idx ^ 1
        side = "R" if (idx % 2 == 0) else "L"
        proof.append((side, level[sibling_idx]))
        next_level = []
        for i in range(0, len(level), 2):
            next_level.append(sha256_hex("node:" + level[i] + level[i + 1]))
        level = next_level
        idx //= 2
    return level[0], proof


def verify_spv_merkle_proof(tx_id, proof, expected_root):
    """轻节点仅凭区块头中的默克尔根与对数长度兄弟路径核验交易包含性。"""
    cur = sha256_hex("leaf:" + tx_id)
    for side, sibling in proof:
        if side == "R":
            cur = sha256_hex("node:" + cur + sibling)
        else:
            cur = sha256_hex("node:" + sibling + cur)
    return cur == expected_root


def nakamoto_catchup_prob(attacker_share_q, confirmations_z):
    """按中本聪论文泊松追赶模型计算算力占比 q 的攻击者在 z 个确认后逆转主链的概率。"""
    if attacker_share_q >= 0.5:
        return 1.0
    honest_p = 1.0 - attacker_share_q
    ratio = attacker_share_q / honest_p
    lam = confirmations_z * ratio
    prob = 1.0
    for k in range(confirmations_z + 1):
        poisson = (lam ** k) * math.exp(-lam) / math.factorial(k)
        prob -= poisson * (1.0 - (ratio ** (confirmations_z - k)))
    return prob


class UTXOBlockchain:
    """支持工作量证明、UTXO 双花校验与累计工作量最大主链切换的精简区块链仿真器。"""

    def __init__(self, genesis_owner="Alice", genesis_amount=50):
        genesis_utxos = {("genesis", 0): (genesis_owner, genesis_amount)}
        self.blocks = {
            "GENESIS": {
                "prev": None,
                "height": 0,
                "work": 1,
                "utxos": genesis_utxos,
                "merkle_root": sha256_hex("GENESIS"),
            }
        }
        self.head = "GENESIS"

    def mine_and_append(self, parent_hash, txs, leading_zeros=2):
        """在指定父区块后验证 UTXO 交易集并执行哈希谜题工作量证明，按累计工作量更新主链头。"""
        if parent_hash not in self.blocks:
            return False, "UNKNOWN_PARENT"
        parent = self.blocks[parent_hash]
        utxos = dict(parent["utxos"])

        for tx in txs:
            txid = tx["txid"]
            in_sum = 0
            for utxo_ref, spender in tx["inputs"]:
                if utxo_ref not in utxos:
                    return False, "DOUBLE_SPEND_OR_MISSING_UTXO"
                owner, amt = utxos[utxo_ref]
                if owner != spender:
                    return False, "INVALID_SIGNATURE_OWNER"
                in_sum += amt
                del utxos[utxo_ref]
            out_sum = sum(amt for _, amt in tx["outputs"])
            if in_sum < out_sum:
                return False, "INSUFFICIENT_INPUT_VALUE"
            for idx, (receiver, amt) in enumerate(tx["outputs"]):
                utxos[(txid, idx)] = (receiver, amt)

        tx_ids = [tx["txid"] for tx in txs] or ["empty"]
        merkle_root, _ = compute_merkle_proof_root_only(tx_ids)
        prefix = "0" * leading_zeros
        nonce = 0
        while True:
            blk_hash = sha256_hex(f"{parent_hash}|{merkle_root}|{leading_zeros}|{nonce}")
            if blk_hash.startswith(prefix):
                break
            nonce += 1

        block_work = 16 ** leading_zeros
        total_work = parent["work"] + block_work
        self.blocks[blk_hash] = {
            "prev": parent_hash,
            "height": parent["height"] + 1,
            "work": total_work,
            "utxos": utxos,
            "merkle_root": merkle_root,
            "nonce": nonce,
        }
        if total_work > self.blocks[self.head]["work"]:
            self.head = blk_hash
        return True, blk_hash

    def canonical_utxos(self):
        """返回当前累计工作量最大主链顶端的有效 UTXO 集合。"""
        return dict(self.blocks[self.head]["utxos"])


def compute_merkle_proof_root_only(tx_ids):
    """辅助函数，计算非空交易列表的默克尔根。"""
    return compute_merkle_root_and_proof(tx_ids, 0)


# ==============================================================================
# 3. 确定性智能合约燃气计量回滚与重入攻击防护仿真
# ==============================================================================

OPCODE_GAS = {
    "STEP": 3,
    "SSTORE": 5000,
    "CALL": 700,
}


class DeterministicContractVM:
    """具备燃气预扣计量、Out-of-Gas 原子状态回滚与重入防护对比的确定性状态机。"""

    def __init__(self, initial_balances):
        self.balances = dict(initial_balances)
        self.storage = {}

    def execute_metered_tx(self, sender, proposer, contract, program, gas_limit, gas_price=1):
        """执行字节码指令序列，若燃气耗尽则回滚全部合约状态变更并向提议者支付已耗燃气费。"""
        max_fee = gas_limit * gas_price
        if self.balances.get(sender, 0) < max_fee:
            return "INSUFFICIENT_FEE_BALANCE", 0

        snap_balances = dict(self.balances)
        snap_storage = {k: dict(v) for k, v in self.storage.items()}
        gas_used = 0
        pc = 0

        while pc < len(program):
            inst = program[pc]
            op = inst[0]
            cost = OPCODE_GAS[op]
            if gas_used + cost > gas_limit:
                # 燃气耗尽时恢复业务状态快照，但全额扣除 gas_limit 费用补偿验证节点算力开销
                self.balances = snap_balances
                self.storage = snap_storage
                self.balances[sender] -= max_fee
                self.balances[proposer] = self.balances.get(proposer, 0) + max_fee
                return "OUT_OF_GAS_ROLLED_BACK", gas_limit
            gas_used += cost

            if op == "SSTORE":
                _, key, val = inst
                self.storage.setdefault(contract, {})[key] = val
                pc += 1
            elif op == "STEP":
                _, jump_target = inst
                pc = jump_target if jump_target is not None else (pc + 1)
            else:
                pc += 1

        actual_fee = gas_used * gas_price
        self.balances[sender] -= actual_fee
        self.balances[proposer] = self.balances.get(proposer, 0) + actual_fee
        return "SUCCESS", gas_used


class ReentrancyVaultSim:
    """对比先外部转账后清零的易受重入攻击金库合约与遵循检查生效交互准则的安全金库合约。"""

    def __init__(self, deposits, safe_mode=False):
        self.deposits = dict(deposits)
        self.vault_cash = sum(deposits.values())
        self.payouts = {k: 0 for k in deposits}
        self.safe_mode = safe_mode

    def withdraw(self, caller, attacker_hook=None):
        """处理提款调用，展示外部回调重入对未更新状态的不变式破坏及修复机制。"""
        credit = self.deposits.get(caller, 0)
        if credit <= 0 or self.vault_cash < credit:
            return False

        if self.safe_mode:
            # 检查生效交互模式，在发起外部调用转移控制流之前先行完成内部账本清零
            self.deposits[caller] = 0
            self.vault_cash -= credit
            self.payouts[caller] += credit
            if attacker_hook is not None:
                attacker_hook(self)
            return True

        # 脆弱模式，先向外部合约转账并触发对方回调钩子，返回后才将内部存款清零
        self.vault_cash -= credit
        self.payouts[caller] += credit
        if attacker_hook is not None:
            attacker_hook(self)
        self.deposits[caller] = 0
        return True
