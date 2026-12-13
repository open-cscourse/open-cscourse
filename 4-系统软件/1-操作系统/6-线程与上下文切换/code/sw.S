/* 两条执行流之间的切换，以及给一条新执行流伪造的第一现场。x86-64 System V 调用约定。 */
        .text
        .globl  sw
        .type   sw, @function
/* void sw(void **save_sp, void **load_sp);
   把被调用者保存的六个寄存器压到当前栈上，记下栈指针，换成另一条执行流的栈指针，
   再把那边压着的六个寄存器弹回来。最后的 ret 取出的是那条执行流当初压下的返回地址。 */
sw:
        pushq   %rbp
        pushq   %rbx
        pushq   %r12
        pushq   %r13
        pushq   %r14
        pushq   %r15
        movq    %rsp, (%rdi)            /* 保存自己的栈指针 */
        movq    (%rsi), %rsp            /* 换栈：这一条指令之后就在另一条执行流上了 */
        popq    %r15
        popq    %r14
        popq    %r13
        popq    %r12
        popq    %rbx
        popq    %rbp
        ret
        .size   sw, .-sw

        .globl  sw_start
        .type   sw_start, @function
/* 伪造的现场里，入口地址放在 %r13、参数放在 %r12，第一次切过来时由这个跳板把它们接上。
   跳转而不是调用，被切过来的函数因此看到的栈指针与被正常调用时一样。 */
sw_start:
        movq    %r12, %rdi
        jmp     *%r13
        .size   sw_start, .-sw_start

        .section .note.GNU-stack,"",@progbits
