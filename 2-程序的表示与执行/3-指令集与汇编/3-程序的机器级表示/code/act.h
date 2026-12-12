/* 七种激活函数的编号，连续标号那两版 switch 的 case 标号就是它们 */
#ifndef ACT_H
#define ACT_H
enum { ACT_IDENT, ACT_RELU, ACT_RELU6, ACT_ABS, ACT_STEP, ACT_HALF, ACT_NEG, ACT_N };
int activate(int kind, int v);
int activate_chain(int kind, int v);
int activate_sparse(int kind, int v);
extern const int sparse_kinds[ACT_N];   // 稀疏那一版用的七个标号
#endif
