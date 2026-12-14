// 本小节各步共用的最小张量：一块缓冲区，加上形状、步长、偏移、数据类型和设备。
#ifndef TENSOR_H
#define TENSOR_H
#include <stddef.h>

#define MAXDIM 4

typedef enum { F32, I32 } DType;            // 元素的数据类型
typedef enum { CPU, ACC, DEV_N } Dev;       // 设备：CPU，以及一台另写一份核函数的加速器
typedef enum { OP_ADD, OP_MUL, OP_N } Op;   // 本小节用到的两个按元素算子

typedef struct {
  void *buf;             // 底层连续缓冲区首地址，多个张量视图可指向同一区域
  int   ndim;            // 张量的维度数量
  int   shape[MAXDIM];   // 各个维度的逻辑长度
  int   stride[MAXDIM];  // 以元素个数为单位，该维度前进一格时在线性缓冲区中跨越的步长
  int   offset;          // 当前张量首元素在底层缓冲区中的起始元素偏移量
  DType dtype;           // 元素的数据类型，决定单元素字节宽度与算子实现选择
  Dev   dev;             // 底层缓冲区所属的计算设备，决定内存管理与核函数分派
} Tensor;

typedef void (*Kernel)(const Tensor *, const Tensor *, Tensor *);

long   t_numel(const Tensor *t);                   // 元素总数，等于各维长度之积
long   t_at(const Tensor *t, const int *idx);      // 多维下标折算成缓冲区里的线性下标
void   t_step(const Tensor *t, int *idx);          // 把多维下标推进一格，末维进位
int    t_is_contiguous(const Tensor *t);           // 步长是否正好是行主序的那一组
Tensor t_new(int ndim, const int *shape, DType dtype, Dev dev);
Tensor t_transpose(Tensor t, int i, int j);        // 交换两维
Tensor t_slice(Tensor t, int dim, int begin, int len);
Tensor t_expand(Tensor t, int dim, int len);       // 把长度为 1 的一维广播到 len
Tensor t_compact(const Tensor *t);                 // 按逻辑顺序抄进一块新的连续缓冲区
void   t_release(const Tensor *t);                 // 把缓冲区还给设备的空闲块链表
float  t_get(const Tensor *t, int i, int j);
void   t_set(const Tensor *t, int i, int j, float v);
void   t_matmul(const Tensor *a, const Tensor *b, Tensor *c);
void   t_call(Op op, const Tensor *a, const Tensor *b, Tensor *c);
void   t_register(Op op, Dev dev, Kernel f);       // 往分派表里填一格
int    t_has(Op op, Dev dev);                      // 这一格填了没有
void   t_boot(void);                               // 注册 CPU 上的两个算子
void   t_ewise_f32(const Tensor *a, const Tensor *b, Tensor *c, int mul);
void   t_flat_add(const Tensor *a, const Tensor *b, Tensor *c);  // 全连续时的快路径
double t_now(void);                                // 墙上时钟，单位秒

extern long t_alloc_new, t_alloc_hit, t_calls[DEV_N];

#endif
