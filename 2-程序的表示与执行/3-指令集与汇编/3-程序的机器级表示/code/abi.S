/* 手写的汇编，按 System V AMD64 ABI 第 3.2 节的规定放参数、取返回值。
   前六个整数参数依次装进 rdi、rsi、rdx、rcx、r8、r9，第七个起压栈，次序由右向左，
   每个参数占满一个八字节；call 执行之前栈指针必须是 16 的倍数。 */
        .text

/* void call_nine(void)：调用 C 写的 nine(1, 2, ..., 9) */
        .globl  call_nine
        .type   call_nine, @function
call_nine:
        pushq   %rbp                    /* %rbp 由被调用者保存，用它记住原来的栈指针 */
        movq    %rsp, %rbp
        andq    $-16, %rsp              /* 先把栈指针对齐到 16 字节 */
        movl    $1, %edi                /* 第 1 到第 6 个参数走寄存器 */
        movl    $2, %esi
        movl    $3, %edx
        movl    $4, %ecx
        movl    $5, %r8d
        movl    $6, %r9d
        subq    $32, %rsp               /* 三个栈上参数占 24 字节，补到 32 以保持对齐 */
        movl    $7, (%rsp)              /* 第 7 个参数紧挨着返回地址，地址最低 */
        movl    $8, 8(%rsp)
        movl    $9, 16(%rsp)
        call    nine
        movq    %rbp, %rsp              /* 恢复栈指针与 %rbp，合同要求返回时它们原样 */
        popq    %rbp
        ret
        .size   call_nine, .-call_nine

/* struct pair ret_pair(void)：8 字节的结构体整个装在 %rax 里，低 4 字节是第一个成员 */
        .globl  ret_pair
        .type   ret_pair, @function
ret_pair:
        movabsq $0x0000002c0000002a, %rax
        ret
        .size   ret_pair, .-ret_pair

/* struct quad ret_quad(void)：16 字节占两个八字节，依次用 %rax 与 %rdx */
        .globl  ret_quad
        .type   ret_quad, @function
ret_quad:
        movabsq $0x0000002c0000002a, %rax
        movabsq $0x000000500000004e, %rdx
        ret
        .size   ret_quad, .-ret_quad

/* struct big ret_big(void)：24 字节超过两个八字节，调用者在自己的栈帧里备好空间，
   把地址作为一个隐藏的第一参数放在 %rdi 里，被调用者写进去并把同一个地址放回 %rax */
        .globl  ret_big
        .type   ret_big, @function
ret_big:
        movl    $42, (%rdi)
        movl    $44, 4(%rdi)
        movl    $78, 8(%rdi)
        movl    $80, 12(%rdi)
        movl    $114, 16(%rdi)
        movl    $116, 20(%rdi)
        movq    %rdi, %rax
        ret
        .size   ret_big, .-ret_big

        .section .note.GNU-stack,"",@progbits
