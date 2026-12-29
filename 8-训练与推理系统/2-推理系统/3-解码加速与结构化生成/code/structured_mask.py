"""基于有限状态自动机的 JSON 模式词表位掩码预缓存与受限投机解码验证。"""

import math
import random
from speculative_decoding import sample_categorical, speculative_step


def softmax(logits: list[float]) -> list[float]:
    """对可能包含 -inf 的对数几率向量做数值稳定归一化。"""
    finite = [x for x in logits if x > -1e30]
    if not finite:
        raise ValueError("所有词元均被掩码屏蔽，当前文法状态无合法后继")
    max_val = max(finite)
    exps = [0.0 if x <= -1e30 else math.exp(x - max_val) for x in logits]
    total = sum(exps)
    return [val / total for val in exps]


# 按预编译整数位掩码屏蔽非法词元，将非法位置的对数几率置为 -inf
def apply_bitmask(logits: list[float], bitmask: int) -> list[float]:
    return [
        logit if (bitmask >> tid) & 1 else -math.inf
        for tid, logit in enumerate(logits)
    ]


class JsonStatusGrammar:
    """编译目标格式 {"status":"ok"|"err","code":200|404|500} 的字符级确定有限自动机。"""

    ACCEPT_STATE = 99

    def __init__(self, vocab: list[str]) -> None:
        self.vocab = vocab
        self.char_dfa = self._build_char_dfa()
        # 离线预缓存：状态 -> (合法词元打包位掩码, {词元下标: 推进后的新状态})
        self.bitmask_cache: dict[int, int] = {}
        self.token_next_state: dict[int, dict[int, int]] = {}
        self._precompute_vocab_masks()
        self.history: list[int] = [0]

    def _build_char_dfa(self) -> dict[int, dict[str, int]]:
        """将固定键名与枚举值展开为字符级状态转移表。"""
        transitions: dict[int, dict[str, int]] = {}
        next_id = 1

        def add_literal(start: int, text: str, end: int | None = None) -> int:
            nonlocal next_id
            cur = start
            for idx, ch in enumerate(text):
                is_last = idx == len(text) - 1
                dst = end if (is_last and end is not None) else next_id
                if not (is_last and end is not None):
                    next_id += 1
                transitions.setdefault(cur, {})[ch] = dst
                cur = dst
            return cur

        s_val = add_literal(0, '{"status":"')
        s_after_ok = add_literal(s_val, "ok")
        add_literal(s_val, "err", end=s_after_ok)
        s_code = add_literal(s_after_ok, '","code":')
        s_close = next_id
        next_id += 1
        for code_str in ("200", "404", "500"):
            add_literal(s_code, code_str, end=s_close)
        add_literal(s_close, "}", end=self.ACCEPT_STATE)
        transitions.setdefault(self.ACCEPT_STATE, {})
        return transitions

    def _precompute_vocab_masks(self) -> None:
        """离线扫描词表，为每个自动机状态预编译可达终态的合法词元位图与跳转目标。"""
        raw_jumps: dict[int, dict[int, int]] = {}
        for state in self.char_dfa:
            jump: dict[int, int] = {}
            for tid, piece in enumerate(self.vocab):
                cur = state
                valid = len(piece) > 0
                for ch in piece:
                    nxt = self.char_dfa.get(cur, {}).get(ch)
                    if nxt is None:
                        valid = False
                        break
                    cur = nxt
                if valid:
                    jump[tid] = cur
            raw_jumps[state] = jump

        # 反向可达性剪枝：剔除落入无法用词表中完整子词抵达终态的半字符边界转移
        reachable = {self.ACCEPT_STATE}
        changed = True
        while changed:
            changed = False
            for state, jump in raw_jumps.items():
                if state not in reachable and any(dst in reachable for dst in jump.values()):
                    reachable.add(state)
                    changed = True

        for state, jump in raw_jumps.items():
            mask = 0
            clean_jump: dict[int, int] = {}
            for tid, dst in jump.items():
                if dst in reachable:
                    mask |= 1 << tid
                    clean_jump[tid] = dst
            self.bitmask_cache[state] = mask
            self.token_next_state[state] = clean_jump

    @property
    def state(self) -> int:
        return self.history[-1]

    def current_bitmask(self) -> int:
        return self.bitmask_cache[self.state]

    def advance(self, token_id: int) -> None:
        nxt = self.token_next_state[self.state][token_id]
        self.history.append(nxt)

    def rollback(self, steps: int) -> None:
        if steps > 0:
            del self.history[-steps:]

    def reset(self) -> None:
        self.history = [0]


def constrained_speculative_round(
    grammar: JsonStatusGrammar,
    draft_logit_fn,
    target_logit_fn,
    prefix: list[int],
    gamma: int,
    rng: random.Random,
) -> list[int]:
    """文法状态随草稿同步推进、拒绝时精确回滚的无损受限投机解码单轮步骤。"""
    draft_tokens: list[int] = []
    draft_probs: list[list[float]] = []
    step_masks: list[int] = []

    for _ in range(gamma):
        if grammar.state == grammar.ACCEPT_STATE:
            break
        mask = grammar.current_bitmask()
        step_masks.append(mask)
        q_probs = softmax(apply_bitmask(draft_logit_fn(prefix + draft_tokens), mask))
        tok = sample_categorical(q_probs, rng)
        draft_probs.append(q_probs)
        draft_tokens.append(tok)
        grammar.advance(tok)

    actual_gamma = len(draft_tokens)
    if actual_gamma == 0:
        return []

    # 目标模型一次并行算出 actual_gamma + 1 个位置的原始对数几率，并逐位施加对应状态掩码
    raw_target_logits = target_logit_fn(prefix, draft_tokens)
    target_probs: list[list[float]] = []
    for i in range(actual_gamma):
        target_probs.append(softmax(apply_bitmask(raw_target_logits[i], step_masks[i])))

    # 若全部草稿均通过，奖励词元需受限于推进 actual_gamma 步之后的文法状态掩码
    if grammar.state != grammar.ACCEPT_STATE:
        bonus_mask = grammar.current_bitmask()
        target_probs.append(
            softmax(apply_bitmask(raw_target_logits[actual_gamma], bonus_mask))
        )
    else:
        # 已达终态时无需奖励词元，填充占位分布并在返回前截断
        target_probs.append([1.0 / len(grammar.vocab)] * len(grammar.vocab))

    reached_accept_in_draft = grammar.state == grammar.ACCEPT_STATE
    out_tokens = speculative_step(draft_probs, draft_tokens, target_probs, rng)

    # 若草稿末步已抵达文法终态且全部草稿均被接受，截除多余奖励词元
    if reached_accept_in_draft and len(out_tokens) == actual_gamma + 1:
        return out_tokens[:actual_gamma]

    # 计算被拒绝的草稿步数，回滚自动机历史栈并对修正/奖励词元推进一次状态
    if len(out_tokens) <= actual_gamma:
        rejected_count = actual_gamma - (len(out_tokens) - 1)
        grammar.rollback(rejected_count)
        grammar.advance(out_tokens[-1])
    else:
        grammar.advance(out_tokens[-1])
    return out_tokens
