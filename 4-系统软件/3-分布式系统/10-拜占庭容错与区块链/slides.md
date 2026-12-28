# 拜占庭容错与区块链

## 本节逻辑脉络与核心系统问题

<!-- 大纲 拜占庭容错与 PBFT -->

![](fig/roadmap.svg){width=72%}

围绕跨机构恶意双面欺骗与开放网络女巫攻击两大难题，本节从许可域 PBFT 共识推进至比特币工作量证明账本，最终贯通确定性智能合约与二层 Rollup 扩容。

## 拜占庭容错法定人数下界与 PBFT 三阶段共识

![](fig/bft_pbft.svg){width=58%}

异步活性限制单轮至多等待 $N - f$ 台响应，两法定人数交集剔除 $f$ 台双面节点后仍须含诚实见证者，推出 $N \ge 3f + 1$；PBFT 借准备与提交锁住跨视图安全，HotStuff 靠门限签名降至 $O(N)$ 通信。

## 拜占庭交集下界与 PBFT 投票核心实现

::: {.并排 left=46%}
```python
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
```

```python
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
```
:::

四节点集群以 `3` 票法定人数抵御主节点双面发包，冲突分支均无法越过门槛并安全触发视图切换。

## 比特币哈希链、默克尔树 SPV 与分叉收敛

<!-- 大纲 比特币与中本聪共识 -->

![](fig/blockchain_utxo.svg){width=58%}

工作量证明将投票权锚定于稀缺物理算力以抵御女巫攻击；轻节点凭 `80` 字节区块头与 $O(\log_2 M)$ 默克尔路径验真，UTXO 账本沿最大累计工作量主链实现概率终局收敛。

## 默克尔树轻节点验证与中本聪追赶概率实现

::: {.并排 left=48%}
```python
def verify_spv_merkle_proof(tx_id, proof, expected_root):
    """轻节点仅凭区块头中的默克尔根与对数长度兄弟路径核验交易包含性。"""
    cur = sha256_hex("leaf:" + tx_id)
    for side, sibling in proof:
        if side == "R":
            cur = sha256_hex("node:" + cur + sibling)
        else:
            cur = sha256_hex("node:" + sibling + cur)
    return cur == expected_root
```

```python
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
```
:::

`1024` 笔交易仅需 `10` 个兄弟哈希即可完成 SPV 核验；攻击算力占 `10%` 时等待 `6` 个确认块可将双花逆转率压至 `0.0243%`。

## 确定性智能合约燃气回滚与二层 Rollup 扩容

<!-- 大纲 智能合约与扩容架构 -->

![](fig/evm_rollup.svg){width=56%}

确定性虚拟机按字节码扣减预付燃气并在耗尽时原子回滚业务状态，配合检查生效交互准则防范跨合约重入；二层 Rollup 将链下高频批量执行与一层数据可用性验证彻底解耦。

## 燃气耗尽原子回滚与检查生效交互防护实现

::: {.并排 left=52%}
```python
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
```

```python
        if self.safe_mode:
            # 检查生效交互模式，在发起外部调用转移控制流之前先行完成内部账本清零
            self.deposits[caller] = 0
            self.vault_cash -= credit
            self.payouts[caller] += credit
            if attacker_hook is not None:
                attacker_hook(self)
            return True
```
:::

死循环触发燃气耗尽后合约存储保持零污染且照扣手续费；外部调用前先行清零内部账本可彻底阻断递归重入盗提。

## 分布式共识范式与区块链扩容架构对照

| 共识与执行范式 | 准入边界与容错阈值 | 终局延迟与吞吐量级 | 代表系统与核心代价边界 |
|---|---|---|---|
| 机房崩溃容错（CFT） | 受控许可域，$N \ge 2f + 1$ | 毫秒级确定终局，数万 TPS | `Paxos`、`Raft`，无法抵御恶意篡改报文 |
| 许可拜占庭容错（BFT） | 联盟认证域，$N \ge 3f + 1$ | 亚秒至秒级确定终局，数千 TPS | `PBFT`（$O(N^2)$）、`HotStuff`（线性 $O(N)$） |
| 工作量证明公链（PoW） | 开放无许可，诚实算力过半 | 十分钟至小时概率终局，约七 TPS | `Bitcoin`，抵御女巫攻击但算力电力开销高 |
| 权益证明配二层 Rollup | 质押准入，诚实质押超三分之二 | 检查点确定终局，二层达数千 TPS | `Ethereum Gasper` 配乐观欺诈证明或零知识证明 |

从单机房崩溃容错协调直至开放广域网可验证状态机复制，分布式系统在信任边界与通信效率之间完成了严密闭环。
