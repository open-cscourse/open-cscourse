/* 手写的隐藏层，接口与 nn.c 里的 layer1 完全一样：
   void layer1_asm(const int (*w)[IN], const int *b, const int *x, int *y)
   四个参数按 System V AMD64 ABI 装在 %rdi、%rsi、%rdx、%rcx 里。本函数不调用别人，
   用到的 %rax、%r9、%r10、%r11 又都属于被调用的函数，所以序言和尾声都是空的。 */
        .text

/* 一次乘加：从权重和输入里各取一个 Q8 的数，乘起来累加到 %eax 上 */
        .macro  MAC off
        movl    \off(%rdi), %r9d
        imull   \off(%rdx), %r9d
        addl    %r9d, %eax
        .endm

        .globl  layer1_asm
        .type   layer1_asm, @function
layer1_asm:
        xorl    %r10d, %r10d            /* i 按字节数，从 0 数到 HID * 4 */
.Lrow:
        xorl    %eax, %eax              /* 累加器，Q16 */
        MAC     0                       /* 内层循环整个展开：行长 IN 是编译期就知道的 */
        MAC     4
        MAC     8
        MAC     12
        MAC     16
        MAC     20
        MAC     24
        MAC     28
        sarl    $8, %eax                /* 回到 Q8 */
        addl    (%rsi,%r10,1), %eax     /* 加偏置 */
        xorl    %r9d, %r9d
        testl   %eax, %eax
        cmovs   %r9d, %eax              /* ReLU，不用分支 */
        movl    %eax, (%rcx,%r10,1)
        addq    $32, %rdi               /* 下一行：IN * 4 个字节 */
        addq    $4, %r10
        cmpq    $16, %r10
        jne     .Lrow
        ret
        .size   layer1_asm, .-layer1_asm

        .section .note.GNU-stack,"",@progbits
