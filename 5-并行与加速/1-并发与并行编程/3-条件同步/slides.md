# 条件同步

## 忙等做对一个有界队列，代价是两条线程都满载

<!-- 大纲 从忙等到内核唤醒 -->

::: 上下
![](fig/queue.svg){width=78%}

```c
    pthread_mutex_lock(&lk);
    if (r.count < CAP) {
      push(&r, v);
      if (waited) {
        r.nwait_p++;
        r.blocked_p += wall() - t0;
        r.delay_p += wall() - r.t_notfull;
      }
      pthread_mutex_unlock(&lk);
      return;
    }
    pthread_mutex_unlock(&lk);
    if (!waited) { waited = 1; t0 = wall(); }
```
:::

4000 个元素一个不丢不重，墙上时间 0.235 秒却花掉 0.459 秒处理器时间，其中 0.251 秒全烧在反复查询上，而条件成立后 1.8 微秒就被发现。

## 睡一小会儿再查：延迟与处理器占用此消彼长

::: {.并排 left=54%}
![](fig/wait.svg){width=100%}

```c
    pthread_mutex_unlock(&lk);
    if (!waited) { waited = 1; t0 = wall(); }
    if (US) usleep((useconds_t)US);
  }
```
:::

睡 100 微秒把浪费压到 0.023 秒，唤醒延迟却涨到 147 微秒；睡 1 毫秒时整件事从 0.24 秒变成 0.65 秒。程序猜不准对方什么时候把条件改成立。

## 条件变量：挂起，等对方改完状态再通知

::: 上下
![](fig/cv.svg){width=80%}

```c
  pthread_mutex_lock(&lk);
  while (r.count == CAP) {
    double t0 = wall();
    r.nwait_p++;
    pthread_cond_wait(&not_full, &lk);
    r.blocked_p += wall() - t0;
    r.delay_p += wall() - r.t_notfull;
  }
  push(&r, v);
  pthread_cond_signal(&not_empty);
  pthread_mutex_unlock(&lk);
```
:::

浪费的处理器时间从 0.251 秒降到 0.049 秒，唤醒延迟 20 微秒，比睡 10 微秒那一档还低，而且不必挑周期。那 0.049 秒是 3725 次挂起与唤醒，每次约 13 微秒。

## 检查与等待之间放掉锁，通知就丢了

::: 上下
![](fig/lost.svg){width=80%}

```c
  pthread_mutex_lock(&lk);
  int go = ready;
  pthread_mutex_unlock(&lk);
  usleep(20000);
  if (!go) {
    pthread_mutex_lock(&lk);
    pthread_cond_wait(&not_empty, &lk);
    pthread_mutex_unlock(&lk);
  }
```
:::

条件变量不记历史，没人在等时发出的通知直接丢掉。实测这个版本卡死，而把检查与等待关在同一次持锁之内的版本立刻醒来。

## 为什么必须用 while 而不是 if

<!-- 大纲 虚假唤醒、惊群与信号量 -->

::: 上下
![](fig/whileif.svg){width=82%}

```c
    if (use_while) {
      while (r.count == 0 && !done) {
        pthread_cond_wait(cv_empty(), &lk);
        wakeups++;
        if (r.count == 0 && !done) requeue++;
      }
    } else if (r.count == 0 && !done) {
      pthread_cond_wait(cv_empty(), &lk);
      wakeups++;
    }
```
:::

用 `if` 的版本在 2000 个元素里扑空 3188 次，用 `while` 的版本扑空 0 次。POSIX 还允许无人通知的虚假唤醒，所以这个循环省不掉。

## 通知一个还是通知全部

::: {.并排 left=52%}
![](fig/herd.svg){width=100%}

```c
static void notify_empty(void) {
  if (bcast) pthread_cond_broadcast(cv_empty()); else pthread_cond_signal(cv_empty());
}
```
:::

八个消费者共用一个条件变量并广播时，13079 次唤醒里 11131 次是白叫的，处理器时间 0.254 秒；各等各的条件变量并只通知一个，降到 0.132 秒。

## 用两个计数信号量重写同一个队列

::: 上下
![](fig/sem.svg){width=62%}

```c
static void put(long v) {
  wait_on(&empty, &r.nwait_p, &r.blocked_p);
  pthread_mutex_lock(&lk);
  push(&r, v);
  pthread_mutex_unlock(&lk);
  sem_post(&fill);
}
```
:::

结果与条件变量版一致，跑完之后 `empty` 与 `fill` 之和回到容量 8。计数信号量适合表达“还剩几个”，条件变量适合表达任意一个关于共享状态的判断。

## 哲学家就餐：五条“等它”连成一圈

<!-- 大纲 经典问题与屏障 -->

::: {.并排 left=44%}
![](fig/phil.svg){width=100%}

```c
    if (limit) while (sem_wait(&seats) == -1 && errno == EINTR) continue;
    pthread_mutex_lock(&forks[first]);
    if (gap) usleep((useconds_t)gap);
    pthread_mutex_lock(&forks[second]);
    acq[id] += wall() - t0;
    work(&chk[id]);
    pthread_mutex_unlock(&forks[second]);
    pthread_mutex_unlock(&forks[first]);
    if (limit) sem_post(&seats);
```
:::

每人先拿左手那把叉子时，实测一顿饭也没吃成就卡住；不人为撑开窗口，五次运行也都在几百顿之内停下。

## 定序取锁与限制同时就餐的人数

::: 上下
![](fig/philfix.svg){width=62%}

```c
  int first = (int)id, second = (int)((id + 1) % P);
  if (order && first > second) { int t = first; first = second; second = t; }
```
:::

两种修法都把那个闭合的环拆开，实测吞吐几乎相同，每秒约 1.9 万顿；同时在吃的只有一人上下，因为抢叉子的 110 微秒比吃饭的 50 微秒还贵。

## 读者写者：两种优先各饿死一方

::: {.并排 left=52%}
![](fig/rw.svg){width=100%}

```c
  if (policy == FAIR) {
    long my = next_tick++;
    while (my != serving) pthread_cond_wait(&c_turn, &lk);
    while (nwriter) pthread_cond_wait(&c_ok, &lk);
    nreader++;
    serving++;
    pthread_cond_broadcast(&c_turn);
```
:::

读优先时写者 0.3 秒里只写进 2 次，写优先时读者只读到 310 次；按到达次序发号排队之后两边的最长等待都只剩 12 毫秒，代价是读的吞吐降到八分之一。

## 自己实现屏障：第一次复用就卡住

::: 上下
![](fig/barrier.svg){width=84%}

```c
static void bar_wait_sense(Bar *b) {
  pthread_mutex_lock(&b->lk);
  int s = !b->sense;
  if (++b->count == b->n) {
    b->count = 0;
    b->sense = s;
    pthread_cond_broadcast(&b->cv);
  } else {
    while (b->sense != s) pthread_cond_wait(&b->cv, &b->lk);
  }
  pthread_mutex_unlock(&b->lk);
}
```
:::

拿计数清零当放行信号时，四条线程二十万轮只放行了 1 条；换成每轮翻转一次的标志，十万轮一次也没卡住，四条线程每轮 29.8 微秒。

## 把队列里的数据换成任务，就是一个线程池

<!-- 大纲 线程池与可扩展同步 -->

::: 上下
![](fig/pool.svg){width=70%}

```c
  for (;;) {
    pthread_mutex_lock(&lk);
    while (count == 0 && !closed) pthread_cond_wait(&not_empty, &lk);
    if (count == 0) { pthread_mutex_unlock(&lk); return NULL; }
    Task t = q[head];
    head = (head + 1) % QCAP;
    count--;
    executed++;
    pthread_cond_signal(&not_full);
    pthread_mutex_unlock(&lk);
    for (int i = 0; i < t.k; i++) work(&wchk[id]);
  }
```
:::

任务有 50 微秒正事时吞吐涨到四条线程之后只再多一成；任务是空壳时八条线程每秒只派发 66 万个，不到一条线程的五分之一，瓶颈已是那一把队列锁。

## 集中式的同步结构在核多时撑不住

![](fig/tree.svg){width=70%}

票号锁每次释放都要让所有等待者重读同一条缓存行，MCS 锁让每人只自旋在自己的节点上；屏障同理，把一个计数器换成一棵树，汇合深度降到 $\log_2 P$。
