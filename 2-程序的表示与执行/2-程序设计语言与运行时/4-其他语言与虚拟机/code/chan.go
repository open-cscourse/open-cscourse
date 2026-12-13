// Go：goroutine、通道与 defer。四个工作协程从一个通道里取任务，把结果送回另一个
// 通道，主协程只管收。运行：go run chan.go
package main

import (
	"fmt"
	"sync"
)

func worker(jobs <-chan int, out chan<- int, wg *sync.WaitGroup) {
	defer wg.Done() // 无论从哪条路径返回，这一句都会在返回前执行
	for j := range jobs {
		out <- j * j
	}
}

func main() {
	const n, nw = 1000, 4
	jobs := make(chan int, 64)
	out := make(chan int, 64)
	var wg sync.WaitGroup
	for i := 0; i < nw; i++ {
		wg.Add(1)
		go worker(jobs, out, &wg) // 一条 go 语句启动一个协程，调用方不等它
	}
	go func() {
		for i := 1; i <= n; i++ {
			jobs <- i
		}
		close(jobs)  // 关闭通道，range 循环随之结束
		wg.Wait()    // 等四个工作协程都退出
		close(out)   // 这时才能关闭结果通道
	}()
	sum := 0
	for v := range out { // 通道同时承担了传数据和定次序两件事
		sum += v
	}

	// 无缓冲通道上的一次收发是一次会合：发送方和接收方都准备好了，通信才发生。
	ping, pong := make(chan int), make(chan int)
	go func() { ping <- 1; <-pong }()
	a := <-ping
	pong <- 2
	fmt.Printf("chan sum=%d workers=%d ping=%d\n", sum, nw, a)
}
