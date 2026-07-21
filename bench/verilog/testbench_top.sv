/*
   1. 生成时钟和复位
   2. 实例化 DUT (apb_gpio) 和 Test 模块 (test)
   3. 用 .* 把同名信号全部连接起来

*/



module testbench_top;
  parameter PDATA_SIZE        = 8;


  /////////////////////////////////////////////////////////
  //
  // Variables
  //
  //APB signals
  logic                    PSEL;
  logic                    PENABLE;
  logic [             3:0] PADDR;
  logic [PDATA_SIZE/8-1:0] PSTRB;
  logic [PDATA_SIZE  -1:0] PWDATA;
  logic [PDATA_SIZE  -1:0] PRDATA;
  logic                    PWRITE;
  logic                    PREADY;
  logic                    PSLVERR;

  //GPIOs
  logic [PDATA_SIZE -1:0] gpio_o, gpio_i, gpio_oe;

  //IRQ
  logic irq_o;


  /////////////////////////////////////////////////////////
  //
  // Clock & Reset
  //
  // bit 二值逻辑
  bit PCLK, PRESETn;
  initial begin : gen_PCLK
      PCLK <= 1'b0;
      forever #10 PCLK = ~PCLK;
  end : gen_PCLK

  // 时间线：    0ns          10ns              42ns
  // PRESETn：  高 (1)  →→  低 (0)  →→→→→     高 (1)
  // 状态：     初始无效     复位中 (持续32ns)   释放，正常工作
  initial begin : gen_PRESETn;
    PRESETn = 1'b1;
    //ensure falling edge of PRESETn
    #10;
    PRESETn = 1'b0;
    #32;
    PRESETn = 1'b1;
  end : gen_PRESETn;


  /////////////////////////////////////////////////////////
  //
  // Instantiate the TB and DUT
  // .* 的含义：它会自动去上一层作用域（这里是 testbench_top 模块） 中
  // 寻找名字完全相同的信号，然后自动连接到该实例的同名端口上。
  test #( .PDATA_SIZE ( PDATA_SIZE ))
  tb ( .* );


  apb_gpio #( .PDATA_SIZE ( PDATA_SIZE ))
  dut ( .* );
 
endmodule : testbench_top