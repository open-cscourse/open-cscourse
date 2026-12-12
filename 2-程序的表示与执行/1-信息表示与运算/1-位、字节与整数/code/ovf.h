/* 这几个函数单独放在一个翻译单元里，免得调用处把它们的参数当成常量折掉。 */
#ifndef OVF_H
#define OVF_H

int plus1_greater(int x);            /* x + 1 > x，有符号 */
int uplus1_greater(unsigned x);      /* x + 1 > x，无符号 */
int bad_overflow_check(int a, int b); /* 用 a + b < a 判断加法是否溢出 */
int good_overflow_check(int a, int b); /* 不触发溢出的判断写法 */
int pow2_steps(int start);           /* 从 start 起反复乘 2，数到不再为正为止 */

#endif
