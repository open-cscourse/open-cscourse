; sum_step 的栈槽形式 LLVM IR（mem2reg 提升前）
define i32 @sum_step(i32 %n) {
entry:
  %n.addr = alloca i32, align 4
  %scale = alloca i32, align 4
  %step = alloca i32, align 4
  %dead = alloca i32, align 4
  %dead2 = alloca i32, align 4
  %acc = alloca i32, align 4
  %i = alloca i32, align 4
  store i32 %n, ptr %n.addr, align 4
  %t0 = mul i32 2, 3
  store i32 %t0, ptr %scale, align 4
  %v.scale = load i32, ptr %scale, align 4
  %t1 = add i32 %v.scale, 4
  store i32 %t1, ptr %step, align 4
  %v.step0 = load i32, ptr %step, align 4
  %t2 = mul i32 %v.step0, 5
  store i32 %t2, ptr %dead, align 4
  %v.dead = load i32, ptr %dead, align 4
  %t3 = add i32 %v.dead, 1
  store i32 %t3, ptr %dead2, align 4
  store i32 0, ptr %acc, align 4
  store i32 0, ptr %i, align 4
  br label %loop_cond

loop_cond:
  %v.i0 = load i32, ptr %i, align 4
  %v.n = load i32, ptr %n.addr, align 4
  %cmp0 = icmp slt i32 %v.i0, %v.n
  br i1 %cmp0, label %loop_body, label %loop_end

loop_body:
  %v.i1 = load i32, ptr %i, align 4
  %cmp1 = icmp slt i32 %v.i1, 4
  br i1 %cmp1, label %then_blk, label %else_blk

then_blk:
  %v.acc0 = load i32, ptr %acc, align 4
  %v.step1 = load i32, ptr %step, align 4
  %add0 = add i32 %v.acc0, %v.step1
  store i32 %add0, ptr %acc, align 4
  br label %if_merge

else_blk:
  %v.acc1 = load i32, ptr %acc, align 4
  %add1 = add i32 %v.acc1, 1
  store i32 %add1, ptr %acc, align 4
  br label %if_merge

if_merge:
  %v.i2 = load i32, ptr %i, align 4
  %inc = add i32 %v.i2, 1
  store i32 %inc, ptr %i, align 4
  br label %loop_cond

loop_end:
  %res = load i32, ptr %acc, align 4
  ret i32 %res
}
