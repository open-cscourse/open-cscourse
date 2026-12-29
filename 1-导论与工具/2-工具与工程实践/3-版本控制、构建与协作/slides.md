# 版本控制、构建与协作

## 内容寻址不可变对象有向无环图

<!-- 大纲 内容寻址对象图与历史拓扑 -->

![](fig/git_object_dag.svg){width=64%}

Git 对对象类型、字节长度与正文统一计算密码学散列值以寻址 `blob`、`tree` 与 `commit` 三类不可变节点。未修改文件跨提交直接复用同一 `blob` 数据块，目录树构成防篡改默克尔树，提交节点沿父指针连成有向无环图。

## 内容寻址对象散列与快照提交实现

::: {.并排 left=55%}
```python
def commit_snapshot(store, files_map, parents, msg):
    """将文件快照写入 blob 与 tree 对象，生成指向父节点的不可变 commit 对象。"""
    entries = []
    for path in sorted(files_map):
        blob_id = hash_git_object(store, "blob", files_map[path])
        entries.append(f"blob {blob_id} {path}")
    tree_id = hash_git_object(store, "tree", "\n".join(entries))
    parent_lines = "".join(f"parent {p}\n" for p in parents)
    commit_body = f"tree {tree_id}\n{parent_lines}\n{msg}"
    return hash_git_object(store, "commit", commit_body), tree_id
```

```python
def hash_git_object(store, obj_type, body):
    """按 Git 对象头部规范计算 SHA-1 内容寻址哈希并存入不可变对象库。"""
    raw = f"{obj_type} {len(body)}\0".encode("utf-8") + body.encode("utf-8")
    oid = hashlib.sha1(raw).hexdigest()
    store[oid] = (obj_type, body)
    return oid
```

每次提交先落盘各文件 `blob` 并汇总生成根 `tree` 摘要，再连同父节点哈希封装进不可变 `commit` 对象，相同内容天然实现零拷贝去重。
:::

## 工作区、暂存索引与轻量分支指针流转

![](fig/git_three_zones.svg){width=64%}

位于 `.git/index` 的暂存索引支持通过 `git add -p` 从混杂改动中挑选单一职责代码块封存快照，并用 `.gitignore` 隔离编译副产物。分支仅是 41 字节的提交哈希引用文件，配合 `git reflog` 可无损找回本地历史节点。

## 三路合并公共祖先比较与变基线性重放

![](fig/merge_vs_rebase.svg){width=64%}

三路合并先沿父指针定位两侧最近公共祖先，自动采纳单侧改动并生成保留分叉轨迹的双亲合并提交。变基操作将增量补丁挪至新基底后重放并重算提交哈希，仅用于整理个人私有分支而严禁改写公共共享分支。

## 提交历史回归故障的对数二分定位

![](fig/git_bisect.svg){width=64%}

面对引入后持续复现的单调回归缺陷，`git bisect` 自动检出嫌疑区间中点运行验证脚本并按退出码逐次折半裁剪范围。在 1024 次历史提交中至多只需 10 次自动化编译探测即可精确锁定首笔引入故障的提交。

## 三路合并冲突判定与二分探测实现

::: {.并排 left=55%}
```python
def three_way_merge(base_tree, ours_tree, theirs_tree):
    """对比最近公共祖先与两侧快照，自动合并单侧改动并标记双侧异向冲突。"""
    merged, conflicts = {}, []
    paths = sorted(set(base_tree) | set(ours_tree) | set(theirs_tree))
    for p in paths:
        b, o, t = base_tree.get(p), ours_tree.get(p), theirs_tree.get(p)
        if o == t:
            if o is not None:
                merged[p] = o
        elif o == b:
            if t is not None:
                merged[p] = t
        elif t == b:
            if o is not None:
                merged[p] = o
        else:
            conflicts.append(p)
    return merged, conflicts
```

```python
def git_bisect_first_bad(commits, is_good_fn):
    """在已知首提交正常且末提交故障的线性历史中二分定位首个引入缺陷的提交。"""
    lo, hi = 0, len(commits) - 1
    probed = []
    while lo + 1 < hi:
        mid = (lo + hi) // 2
        probed.append(commits[mid])
        if is_good_fn(commits[mid]):
            lo = mid
        else:
            hi = mid
    return commits[hi], probed
```

三路合并仅在双侧对同处做出异向修改时报告冲突；二分排错将线性历史排查代价压至对数级。
:::

## 持续集成隔离容器门禁与同行评审

<!-- 大纲 静态分析与持续集成门禁 -->

![](fig/ci_pipeline.svg){width=64%}

拉取请求触发无状态干净容器顺序执行抽象语法树静态扫描、锁文件跨平台构建与回归测试，消除本机残留环境假象。三道机器门禁全绿后，异步同行评审聚焦模块契约边界、并发异常安全与边角测试覆盖。

## 构建有向无环图与增量脏传播剪枝

<!-- 大纲 增量构建图与跨语言交付 -->

![](fig/build_dag.svg){width=64%}

多源文件分离编译与链接建模为构建有向无环图，局部修改仅沿有向边标脏重编受波及的下游子图并支持同层多核并行。经典 Make 依赖文件修改时间戳与 `-MMD` 头文件扫描，现代构建系统则升级为密封动作内容哈希。

## 拓扑序调度与动作内容哈希增量构建

::: {.并排 left=55%}
```python
def incremental_build(rules, source_files, action_cache):
    """按拓扑序遍历构建有向无环图，比对命令参数与输入内容摘要执行最小增量构建。"""
    digests = {k: hashlib.sha256(v.encode()).hexdigest() for k, v in source_files.items()}
    rebuilt, skipped = [], []
    for target in topological_order(rules):
        spec = rules[target]
        dep_sig = "|".join(f"{d}={digests[d]}" for d in spec["deps"])
        act_digest = hashlib.sha256(f"{spec['cmd']}||{dep_sig}".encode()).hexdigest()
        if action_cache.get(target) == act_digest:
            skipped.append(target)
        else:
            action_cache[target] = act_digest
            rebuilt.append(target)
        digests[target] = act_digest
    return rebuilt, skipped
```

- 拓扑排序在启动前拦截依赖环路并划分并行层
- 命令编译宏与全部输入摘要合算为 `act_digest`
- 消除改编译宏漏编与切分支刷时间戳假重编
- 配合密封沙箱支持全团队共享远程构建缓存
:::

## 语义化版本锁文件与跨语言混合打包

![](fig/cross_lang_pkg.svg){width=64%}

语义化版本约定接口兼容区间以支撑传递依赖图求解，随库提交的锁文件进一步钉死全树精确版本与发行包 SHA-256 摘要。跨语言混合工程经 `pybind11` 与 DLPack 零拷贝绑定及隔离元构建，封装为免编译器安装的 `.whl` 二进制轮子包。

## 版本契约校验与锁文件摘要核验实现

::: {.并排 left=55%}
```python
def verify_lockfile(lock_entries, artifact_blobs):
    """逐项核对下载发行包的精确版本号与 SHA-256 摘要是否同入库锁文件完全吻合。"""
    mismatches = []
    for pkg, expected in sorted(lock_entries.items()):
        actual = artifact_blobs.get(pkg)
        if actual is None or actual["version"] != expected["version"]:
            mismatches.append((pkg, "version_mismatch"))
            continue
        digest = hashlib.sha256(actual["payload"].encode("utf-8")).hexdigest()
        if digest != expected["sha256"]:
            mismatches.append((pkg, "hash_mismatch"))
    return len(mismatches) == 0, mismatches
```

```python
def caret_compatible(version, req_min):
    """校验候选版本号 (major, minor, patch) 是否满足语义化版本插入符契约 ^req_min。"""
    if version < req_min:
        return False
    if req_min[0] > 0:
        return version[0] == req_min[0]
    if req_min[1] > 0:
        return version[0] == 0 and version[1] == req_min[1]
    return version == req_min
```

插入符契约接纳向后兼容升级并拦截主版本跃迁；入库锁文件通过逐包校验精确版本与 SHA-256 摘要阻断时间漂移与篡改。
:::

## 三代构建体系对比与协同工程闭环

| 构建体系代表 | 规则抽象粒度 | 增量过期判定依据 | 跨平台与头文件治理 | 跨机器远程缓存 |
|---|---|---|---|---|
| 经典 Make | 文件级目标与命令 | 文件修改时间戳 `mtime` | `-MMD` 扫描加手写分支 | 需外挂 `ccache` |
| CMake + Ninja | 模块化目标与传递属性 | `mtime` 加静态命令日志 | 自动探测异构工具链 | 配 `sccache` 共享目标块 |
| Bazel / Buck2 | 密封沙箱纯函数动作 | 命令参数与输入内容哈希 | 强制显式边界与沙箱隔离 | 原生支持全图分布式缓存 |

内容寻址历史对象图、干净容器持续集成评审门禁、动作哈希增量构建与密码学锁文件跨语言打包环环相扣，共同构筑大型系统可复现演进的工程底座。
