/* 两个手写的激活函数，算的都是 ReLU。按 System V AMD64 ABI 的规定，%rbx、%rbp 与
   %r12 到 %r15 属于调用者，被调用的函数必须把它们原样还回去；其余寄存器属于被调用的
   函数，想怎么用都可以。act_polite 守这一条，act_rude 不守。 */
        .text

/* int act_polite(int v)：先把要用的五个寄存器存起来，返回前恢复 */
        .globl  act_polite
        .type   act_polite, @function
act_polite:
        pushq   %rbx
        pushq   %r12
        pushq   %r13
        pushq   %r14
        pushq   %r15
        movl    $0, %ebx                /* 拿这五个寄存器当草稿纸 */
        movl    $0, %r12d
        movl    $0, %r13d
        movl    $0, %r14d
        movl    $0, %r15d
        xorl    %eax, %eax              /* ReLU：v 为负时取 0 */
        testl   %edi, %edi
        cmovns  %edi, %eax
        popq    %r15
        popq    %r14
        popq    %r13
        popq    %r12
        popq    %rbx
        ret
        .size   act_polite, .-act_polite

/* int act_rude(int v)：同样的计算，同样拿那五个寄存器当草稿纸，但不存不恢复 */
        .globl  act_rude
        .type   act_rude, @function
act_rude:
        movl    $0, %ebx
        movl    $0, %r12d
        movl    $0, %r13d
        movl    $0, %r14d
        movl    $0, %r15d
        xorl    %eax, %eax
        testl   %edi, %edi
        cmovns  %edi, %eax
        ret
        .size   act_rude, .-act_rude

/* long probe_rbx(int (*f)(int))：在 %rbx 里放一个记号，调用 f，再把调用之后的
   %rbx 原样交回去。守约定的 f 让记号完好无损，不守的让它变成别的东西。 */
        .globl  probe_rbx
        .type   probe_rbx, @function
probe_rbx:
        pushq   %rbx                    /* 本函数自己也要守这条约定 */
        movq    %rdi, %rax              /* %rdi 是第一个参数寄存器，马上要装 f 的参数 */
        movabsq $0x1234567812345678, %rbx
        movl    $-300, %edi
        call    *%rax
        movq    %rbx, %rax
        popq    %rbx
        ret
        .size   probe_rbx, .-probe_rbx

        .section .note.GNU-stack,"",@progbits
