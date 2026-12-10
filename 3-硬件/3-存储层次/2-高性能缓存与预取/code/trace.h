// 用 C 程序生成访存记录：每次读写一个 8 字节元素，就把一项 Access 交给 trace_sink。
extern void (*trace_sink)(const Access *);   // 默认是 cache_access
extern int trace_core;                       // 记录里每一项的核编号

void trace_rows(int n);              // 对 n×n 的 double 矩阵按行优先遍历
void trace_cols(int n);              // 按列优先遍历
void trace_matmul(int n);            // 朴素的三重循环矩阵乘法 C = A × B
void trace_blocked(int n, int b);    // 分成 b×b 的小块的矩阵乘法
void trace_blocked_spm(int n, int b);   // 小块先搬进便笺存储再计算的矩阵乘法
void trace_chase(int nodes, int steps); // 沿随机的环做指针追逐
void trace_strided(int count, int stride);   // 以 stride 字节为步长读 count 次
void trace_sweep(uint32_t base, uint32_t bytes, int rounds);   // 反复顺序扫描一块区域
void trace_vecadd(int n);         // c[i] = a[i] + b[i]，同时顺序访问三个数组
