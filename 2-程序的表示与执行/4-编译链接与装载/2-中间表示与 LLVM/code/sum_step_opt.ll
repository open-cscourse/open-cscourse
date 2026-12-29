; sum_step 经 sccp 与 dce 优化后的 SSA LLVM IR
define i32 @sum_step(i32 %n) {
entry:
  br label %loop_cond

loop_cond:
  %acc.1 = phi i32 [ 0, %entry ], [ %acc.4, %if_merge ]
  %i.1 = phi i32 [ 0, %entry ], [ %i.2, %if_merge ]
  %cmp0 = icmp slt i32 %i.1, %n
  br i1 %cmp0, label %loop_body, label %loop_end

loop_body:
  %cmp1 = icmp slt i32 %i.1, 4
  br i1 %cmp1, label %then_blk, label %else_blk

then_blk:
  %acc.2 = add i32 %acc.1, 10
  br label %if_merge

else_blk:
  %acc.3 = add i32 %acc.1, 1
  br label %if_merge

if_merge:
  %acc.4 = phi i32 [ %acc.2, %then_blk ], [ %acc.3, %else_blk ]
  %i.2 = add i32 %i.1, 1
  br label %loop_cond

loop_end:
  ret i32 %acc.1
}
