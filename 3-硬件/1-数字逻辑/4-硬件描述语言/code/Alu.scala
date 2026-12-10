// 用 Chisel 写的 32 位 ALU，功能与 alu.v 相同，按 Chisel 6 的接口写成。
// 本书的测试不编译这个文件，运行它需要 Scala、sbt 和 Chisel。
import chisel3._
import chisel3.util._

class Alu extends Module {
  val io = IO(new Bundle {
    val a  = Input(UInt(32.W))
    val b  = Input(UInt(32.W))
    val op = Input(UInt(4.W))
    val y  = Output(UInt(32.W))
  })

  val sh = io.b(4, 0)                                  // 移位量只取低 5 位
  io.y := MuxLookup(io.op, 0.U(32.W))(Seq(
    0.U -> (io.a + io.b),
    1.U -> (io.a - io.b),
    2.U -> (io.a & io.b),
    3.U -> (io.a | io.b),
    4.U -> (io.a ^ io.b),
    5.U -> (io.a << sh)(31, 0),                        // 左移后位宽变大，截回 32 位
    6.U -> (io.a >> sh),
    7.U -> (io.a.asSInt >> sh).asUInt,                 // 有符号数右移是算术右移
    8.U -> (io.a.asSInt < io.b.asSInt).asUInt,
    9.U -> (io.a < io.b).asUInt
  ))
}

object Main extends App {
  // 展开 Alu，生成 SystemVerilog 文件
  circt.stage.ChiselStage.emitSystemVerilogFile(new Alu)
}
