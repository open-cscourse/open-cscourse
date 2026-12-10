// 用 C 程序生成访存记录：每次读写一个 8 字节元素就调用一次 cache_access。
void trace_rows(int n);              // 对 n×n 的 double 矩阵按行优先遍历
void trace_cols(int n);              // 按列优先遍历
void trace_matmul(int n);            // 朴素的三重循环矩阵乘法 C = A × B
void trace_blocked(int n, int b);    // 分成 b×b 的小块的矩阵乘法
