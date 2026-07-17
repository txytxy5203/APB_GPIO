/////////////////////////////////////////////////////////////////////
//   ,------.                    ,--.                ,--.          //
//   |  .--. ' ,---.  ,--,--.    |  |    ,---. ,---. `--' ,---.    //
//   |  '--'.'| .-. |' ,-.  |    |  |   | .-. | .-. |,--.| .--'    //
//   |  |\  \ ' '-' '\ '-'  |    |  '--.' '-' ' '-' ||  |\ `--.    //
//   `--' '--' `---'  `--`--'    `-----' `---' `-   /`--' `---'    //
//                                             `---'               //
//    APB4 GPIO                                                    //
//                                                                 //
/////////////////////////////////////////////////////////////////////
//                                                                 //
//             Copyright (C) 2017-2020 ROA Logic BV                //
//             www.roalogic.com                                    //
//                                                                 //
//     Unless specifically agreed in writing, this software is     //
//   licensed under the RoaLogic Non-Commercial License            //
//   version-1.0 (the "License"), a copy of which is included      //
//   with this file or may be found on the RoaLogic website        //
//   http://www.roalogic.com. You may not use the file except      //
//   in compliance with the License.                               //
//                                                                 //
//     THIS SOFTWARE IS PROVIDED "AS IS" AND WITHOUT ANY           //
//   EXPRESS OF IMPLIED WARRANTIES OF ANY KIND.                    //
//   See the License for permissions and limitations under the     //
//   License.                                                      //
//                                                                 //
/////////////////////////////////////////////////////////////////////

// +FHDR -  Semiconductor Reuse Standard File Header Section  -------
// FILE NAME      : apb_gpio.sv
// DEPARTMENT     :
// AUTHOR         : rherveille
// AUTHOR'S EMAIL :
// ------------------------------------------------------------------
// RELEASE HISTORY
// VERSION DATE        AUTHOR      DESCRIPTION
// 1.0     2017-03-29  rherveille  initial release
// ------------------------------------------------------------------
// KEYWORDS : AMBA APB4 General Purpose IO GPIO     
// ------------------------------------------------------------------
// PURPOSE  : General purpose IO          
// ------------------------------------------------------------------
// PARAMETERS
//  PARAM NAME        RANGE    DESCRIPTION              DEFAULT UNITS
//  PDATA_SIZE        1+       Databus (and GPIO) size  8       bits
// ------------------------------------------------------------------
// REUSE ISSUES 
//   Reset Strategy      : external asynchronous active low; PRESETn
//   Clock Domains       : PCLK, rising edge
//   Critical Timing     : 
//   Test Features       : na
//   Asynchronous I/F    : no
//   Scan Methodology    : na
//   Instantiations      : na
//   Synthesizable (y/n) : Yes
//   Other               :                                         
// -FHDR-------------------------------------------------------------


/*
 * address  description         comment
 * ------------------------------------------------------------------
 * 0x0      mode register       0=push-pull
 *                              1=open-drain
 * 0x1      direction register  0=input
 *                              1=output
 * 0x2      output register     mode-register=0? 0=drive pad low
 *                                               1=drive pad high
 *                              mode-register=1? 0=drive pad low
 *                                               1=open-drain
 * 0x3      input register      returns data at pad
 * 0x4      trigger type        0=level
 *                              1=edge
 * 0x5      trigger level/edge0 trigger-type=0? 0=no trigger when low
 *                                              1=trigger when low
 *                              trigger-type=1? 0=no trigger on falling edge
 *                                              1=trigger on falling edge
 * 0x6      trigger level/edge1 trigger-type=0? 0=no trigger when high
 *                                              1=trigger when high
 *                              trigger-type=1? 0=no trigger on rising edge
 *                                              1=trigger on rising edge
 * 0x7      trigger status      0=no trigger detected/irq pending
                                1=trigger detected/irq pending
 * 0x8      irq enable          0=disable irq generation
 *                              1=enable irq generation
 */

module apb_gpio #(
  PDATA_SIZE = 8  //must be a multiple of 8
)
(
  input                         PRESETn,  // APB总线复位
                                PCLK,     // APB时钟

  // APB总线控制信号
  
  //CPU 选中这个 GPIO 模块
  input                         PSEL,     // 选中  Peripheral Select   
  input                         PENABLE,  // 使能
  input      [             3:0] PADDR,    // 地址
  input                         PWRITE,   // 读写   1 write   0 read
  input      [PDATA_SIZE/8-1:0] PSTRB,    // 字节选通
  input      [PDATA_SIZE  -1:0] PWDATA,   // 写数据

  output reg [PDATA_SIZE  -1:0] PRDATA,   // 读数据
  output                        PREADY,   // 准备好
  output                        PSLVERR,  // 错误信号

  // GPIO 模块直接向 CPU 发一个 “电脉冲信号”
  output reg                    irq_o,    // 中断请求

  input      [PDATA_SIZE  -1:0] gpio_i,   // 来自外部引脚的数据
  output reg [PDATA_SIZE  -1:0] gpio_o,   // 输出到外部引脚的数据
                                gpio_oe   // 输出使能
);
  //////////////////////////////////////////////////////////////////
  //
  // Constants
  //

  localparam PADDR_SIZE = $bits(PADDR);   // 位宽


  localparam MODE      = 0,
             DIRECTION = 1,
             OUTPUT    = 2,
             INPUT     = 3,
             TR_TYPE   = 4,
             TR_LVL0   = 5,
             TR_LVL1   = 6,
             TR_STAT   = 7,
             IRQ_ENA   = 8;

  //number of synchronisation flipflop stages on GPIO inputs
  localparam INPUT_STAGES = 2;    // 输入同步器的级数


  //////////////////////////////////////////////////////////////////
  //
  // Variables
  //

  //Control registers
  logic [PDATA_SIZE-1:0] mode_reg,
                         dir_reg,
                         out_reg,
                         in_reg,
                         tr_type_reg,
                         tr_lvl0_reg,
                         tr_lvl1_reg,
                         tr_stat_reg,
                         irq_ena_reg;

  // Trigger registers
  // “中断引擎的内部齿轮”
  
  logic [PDATA_SIZE-1:0] tr_in_dly_reg,   // 把当前 in_reg 的值 打一拍（延迟一个时钟周期）。 用来和当前值做比较，从而检测出 上升沿 和 下降沿
                         // 分别存储检测到的 上升沿 和 下降沿 标志（对应位为 1 表示该引脚发生了对应的边沿变化）
                         tr_rising_edge_reg,  
                         tr_falling_edge_reg,
                         tr_status;


  //Input register, to prevent metastability
  // 二维数组  [PDATA_SIZE-1:0] 位宽
  //          [INPUT_STAGES] 级数
  // 
  // 外部引脚 (gpio_i)
//     |
//     v
// [ 第一级同步器 ] input_regs[0]
//     |
//     v
// [ 第二级同步器 ] input_regs[1]  ----->  in_reg (供CPU读取)
//     |
//     |---(打一拍)---> tr_in_dly_reg
//     |                      |
//     |--(当前值 vs 延迟值)--+---> 边沿检测 (tr_rising/falling_edge_reg)
//     |                                      |
//     |                +---------------------+
//     |                |
//     |                v
//     |       [组合逻辑比较] tr_status (实时条件是否满足)
//     |                |
//     |                v (或运算更新)
//     +-------> tr_stat_reg (中断挂起状态，软件写1清除)
//                     |
//                     v (与使能相与)
//                 irq_o (最终中断输出)
  logic [PDATA_SIZE-1:0] input_regs [INPUT_STAGES];


  //////////////////////////////////////////////////////////////////
  //
  // Functions
  //

  //Is this a valid read access?
  function automatic is_read();
    return PSEL & PENABLE & ~PWRITE;
  endfunction : is_read

  //Is this a valid write access?
  function automatic is_write();
    return PSEL & PENABLE & PWRITE;
  endfunction : is_write

  // Is this a valid write to address 0x...?
  // Take 'address' as an argument
  // 判断当前是否为一个 指定地址的 有效写操作
  function automatic is_write_to_adr(input [PADDR_SIZE-1:0] address);
    return is_write() & (PADDR == address);
  endfunction : is_write_to_adr

    // What data is written?
    // - Handles PSTRB, takes previous register/data value as an argument
    // 如果 PSTRB[n] 为 1，则用 PWDATA 对应字节替换原值
    // 如果 PSTRB[n] 为 0，则保留原值（orig_val）对应字节
    // 举例说明（假设 n=1）：
    // n*8 = 8。
    // [8 +: 8] 就是从 bit 8 开始，往上取 8 位，即 bit 15 到 bit 8，等价于 [15:8]
    function automatic [PDATA_SIZE-1:0] get_write_value (input [PDATA_SIZE-1:0] orig_val);
        for (int n=0; n < PDATA_SIZE/8; n++)
            get_write_value[n*8 +: 8] = PSTRB[n] ? PWDATA[n*8 +: 8] : orig_val[n*8 +: 8];
    endfunction : get_write_value

  //Clear bits on write
  //- Handles PSTRB
    //   条件：PSTRB[n] 判断这个字节是否被写入。

    // 如果没选中（0）：保持原值不变。

    // 如果选中（1）：执行 orig_val & ~PWDATA。

    // PWDATA 中为 1 的位，取反后变成 0，orig_val 与上 0 就变成了 0（清除成功）。

    // PWDATA 中为 0 的位，取反后变成 1，orig_val 与上 1 保持原值。
    // 举个 4 位的例子：

    // 原始状态（orig_val）：0b1010（表示 bit1 和 bit3 有中断挂起）。

    // 软件想清除 bit1，于是写 PWDATA = 0b0010。

    // 硬件计算：orig_val & ~PWDATA = 1010 & ~(0010) = 1010 & 1101 = 1000。

    // 结果：bit1 被成功清零，bit3 保持挂起。完美实现了“只清除写 1 的那一位”。
    function automatic [PDATA_SIZE-1:0] get_clearonwrite_value (input [PDATA_SIZE-1:0] orig_val);
        for (int n=0; n < PDATA_SIZE/8; n++)
            get_clearonwrite_value[n*8 +: 8] = 
                PSTRB[n] ? (orig_val[n*8 +: 8] & ~PWDATA[n*8 +: 8]) : orig_val[n*8 +: 8];
    endfunction : get_clearonwrite_value


  //////////////////////////////////////////////////////////////////
  //
  // Module Body
  //

  /*
   * APB accesses
   */
  // The core supports zero-wait state accesses on all transfers.
  // PREADY（准备就绪）：硬拉高，表示 “零等待状态（Zero Wait State）”。
  // CPU 发起读写后，不需要等待，这个 GPIO 模块立刻就能完成数据传输，速度极快。
  // It is allowed to drive PREADY with a hard wired signal
  assign PREADY  = 1'b1; //always ready
  // PSLVERR（从机错误）：硬拉低，表示 “永远不会出错”。
  // 这个模块对任何地址的读写都会响应，不会报错。
  assign PSLVERR = 1'b0; //Never an error


  /*
   * APB Writes
   */
  //APB write to Mode register
  // 异步复位 + 时钟上升沿触发标准写法
  always @(posedge PCLK,negedge PRESETn)
    if      (!PRESETn              ) 
        mode_reg <= {PDATA_SIZE{1'b0}};
    else if ( is_write_to_adr(MODE)) 
        mode_reg <= get_write_value(mode_reg);


  //APB write to Direction register
  always @(posedge PCLK,negedge PRESETn)
    if      (!PRESETn                   ) 
        dir_reg <= {PDATA_SIZE{1'b0}};
    else if ( is_write_to_adr(DIRECTION)) 
        dir_reg <= get_write_value(dir_reg);


  //APB write to Output register
  //treat writes to Input register same
  always @(posedge PCLK,negedge PRESETn)
    if      (!PRESETn                  ) 
        out_reg <= {PDATA_SIZE{1'b0}};
    else if ( is_write_to_adr(OUTPUT) ||  is_write_to_adr(INPUT )  ) 
        out_reg <= get_write_value(out_reg);


  //APB write to Trigger Type register
  always @(posedge PCLK,negedge PRESETn)
    if      (!PRESETn                 ) 
        tr_type_reg <= {PDATA_SIZE{1'b0}};
    else if ( is_write_to_adr(TR_TYPE)) 
        tr_type_reg <= get_write_value(tr_type_reg);


  //APB write to Trigger Level/Edge0 register
  always @(posedge PCLK,negedge PRESETn)
    if      (!PRESETn                 ) 
        tr_lvl0_reg <= {PDATA_SIZE{1'b0}};
    else if ( is_write_to_adr(TR_LVL0)) 
        tr_lvl0_reg <= get_write_value(tr_lvl0_reg);


  //APB write to Trigger Level/Edge1 register
  always @(posedge PCLK,negedge PRESETn)
    if      (!PRESETn                 ) 
        tr_lvl1_reg <= {PDATA_SIZE{1'b0}};
    else if ( is_write_to_adr(TR_LVL1)) 
        tr_lvl1_reg <= get_write_value(tr_lvl1_reg);


  //APB write to Trigger Status register
  //Writing a '1' clears the status register
  always @(posedge PCLK,negedge PRESETn)
    if      (!PRESETn                 ) 
        tr_stat_reg <= {PDATA_SIZE{1'b0}};
    else if ( is_write_to_adr(TR_STAT)) 
        // 这就像一个“锁存器”。只要 tr_status 变成 1（触发事件发生），状态位就会被置 1 并保持住
        // 哪怕下一秒 tr_status 变回 0（电平恢复），状态位依然为 1。 
        tr_stat_reg <= get_clearonwrite_value(tr_stat_reg) | tr_status;
    else                                
        tr_stat_reg <= tr_stat_reg | tr_status;


  //APB write to Interrupt Enable register
    always @(posedge PCLK,negedge PRESETn)
        if      (!PRESETn                 ) 
            irq_ena_reg <= {PDATA_SIZE{1'b0}};
        else if ( is_write_to_adr(IRQ_ENA)) 
            irq_ena_reg <= get_write_value(irq_ena_reg);

  /*
   * APB Reads
   */
    always @(posedge PCLK)
        case (PADDR)
            MODE     : PRDATA <= mode_reg;
            DIRECTION: PRDATA <= dir_reg;
            OUTPUT   : PRDATA <= out_reg;
            INPUT    : PRDATA <= in_reg;
            TR_TYPE  : PRDATA <= tr_type_reg;
            TR_LVL0  : PRDATA <= tr_lvl0_reg;
            TR_LVL1  : PRDATA <= tr_lvl1_reg;
            TR_STAT  : PRDATA <= tr_stat_reg;
            IRQ_ENA  : PRDATA <= irq_ena_reg;
            default  : PRDATA <= {PDATA_SIZE{1'b0}};
        endcase


  /*
   * Internals
   * GPIO内部核心逻辑
   */
  always @(posedge PCLK)
    for (int n=0; n < INPUT_STAGES; n++)
        if (n==0) 
            input_regs[n] <= gpio_i;
        else      
            input_regs[n] <= input_regs[n-1];
  // 外部信号变化后，in_reg 要延迟 2 个时钟周期 
  // 才能看到变化（硬件稳定性的代价）。
  always @(posedge PCLK)
    in_reg <= input_regs[INPUT_STAGES-1];


  // mode
  // 0=push-pull    drive out_reg value onto transmitter input
  // 1=open-drain   always drive '0' onto transmitter
  always @(posedge PCLK)
    for (int n=0; n<PDATA_SIZE; n++)
      gpio_o[n] <= mode_reg[n] ? 1'b0 : out_reg[n];


  // 
  // direction  mode          out_reg
  // 0=input                           disable transmitter-enable (output enable)
  // 1=output   0=push-pull            always enable transmitter
  //            1=open-drain  1=Hi-Z   disable transmitter
  //                          0=low    enable transmitter
  
  // 核心机制：gpio_oe 控制引脚输出缓冲器的使能开关。
  // 如果 gpio_oe = 1：输出缓冲器打开，gpio_o 的电平会驱动到引脚上（引脚处于输出状态）。
  // 如果 gpio_oe = 0：输出缓冲器关闭（高阻态，Z），引脚电平由外部电路决定（引脚处于输入状态）。
  always @(posedge PCLK)
    for (int n=0; n<PDATA_SIZE; n++)
      gpio_oe[n] <= dir_reg[n] & ~(mode_reg[n] ? out_reg[n] : 1'b0);


  /*
   * Triggers
   */

  // delay input register
  // 存了当前值和上一个值 才可以判断出边缘变化（上升沿和下降沿）
  always @(posedge PCLK)
    tr_in_dly_reg <= in_reg;


	//detect rising edge
	always @(posedge PCLK, negedge PRESETn)
		if (!PRESETn) 
			tr_rising_edge_reg <= {PDATA_SIZE{1'b0}};
		else          
			tr_rising_edge_reg <= in_reg & ~tr_in_dly_reg;


	//detect falling edge
	always @(posedge PCLK, negedge PRESETn)
		if (!PRESETn) 
			tr_falling_edge_reg <= {PDATA_SIZE{1'b0}};
		else          
			tr_falling_edge_reg <= tr_in_dly_reg & ~in_reg;


  //trigger status
  always_comb
    for (int n=0; n<PDATA_SIZE; n++)
      case (tr_type_reg[n])
	  	// 电平触发
        0: tr_status[n] = (tr_lvl0_reg[n] & ~in_reg[n]) |
                          (tr_lvl1_reg[n] &  in_reg[n]);
        // 边沿触发
		1: tr_status[n] = (tr_lvl0_reg[n] & tr_falling_edge_reg[n]) |
                          (tr_lvl1_reg[n] & tr_rising_edge_reg [n]);
      endcase


  	/*
   	* Interrupt
   	*/
   	//  tr_status 是一个组合逻辑信号，它像一根神经，实时反映“当前是否满足触发条件”。

	// 之前我们讲过的 tr_stat_reg（中断状态寄存器） 就是被这个 tr_status 驱动的：
	// 当 tr_status 变为 1 时，tr_stat_reg 会被置 1 并锁存。
	// 即使下一秒 tr_status 变回 0（比如边沿触发的情况），tr_stat_reg 依然保持为 1，直到软件写 1 清除它。
	always @(posedge PCLK, negedge PRESETn)
	if (!PRESETn) 
		irq_o <= 1'b0;
	else          
		// 归约或（Reduction OR）   所有位 或
		irq_o <= |(irq_ena_reg & tr_stat_reg);
endmodule
