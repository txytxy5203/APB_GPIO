// write(address, data) 和 read(address) 把底层时序细节（PSEL、PENABLE、PREADY）完全隐藏了。
// 上层测试用例（test.sv）只需关心“往哪个地址写什么数据”，而不需要关心“如何拉高 PSEL、等几个时钟周期”。
// 这正是验证环境中最核心的抽象思维。
module apb_master_bfm #(
  parameter PADDR_SIZE = 16,
  parameter PDATA_SIZE = 32
)
(
  input                         PRESETn,
                                PCLK,

  //APB Master Interface
  output reg                    PSEL,
  output reg                    PENABLE,
  output reg [PADDR_SIZE  -1:0] PADDR,
  output reg [PDATA_SIZE/8-1:0] PSTRB,      // 字节选通
  output reg [PDATA_SIZE  -1:0] PWDATA,
  input      [PDATA_SIZE  -1:0] PRDATA,
  output reg                    PWRITE,
  input                         PREADY,     // 从机发出准备好了信号
  input                         PSLVERR
);

  always @(negedge PRESETn) reset();


  /////////////////////////////////////////////////////////
  //
  // Tasks
  //
  task automatic reset();
    //Reset AHB Bus
    PSEL      = 1'b0;
    PENABLE   = 1'b0;
    // 'hx 表示不定态
    PADDR     = 'hx;
    PSTRB     = 'hx;
    PWDATA    = 'hx;
    PWRITE    = 'hx;
    // 等待复位释放（拉高）后才返回，确保后续任务不会在复位期间执行
    @(posedge PRESETn);
  endtask


  task automatic write (
    input [PADDR_SIZE  -1:0] address,
    input [PDATA_SIZE/8-1:0] strb,
    input [PDATA_SIZE  -1:0] data
  );
    PSEL    = 1'b1;
    PADDR   = address;
    PSTRB   = strb;
    PWDATA  = data;
    PWRITE  = 1'b1;
    @(posedge PCLK);    // 建立 Setup Phase

    PENABLE = 1'b1;
    @(posedge PCLK);    // 数据使能阶段

    while (!PREADY) @(posedge PCLK);    // 等待握手完成（零等待或插入等待状态）

    // 传输完成后，把所有控制信号置为安全状态
    PSEL    = 1'b0;
    PADDR   = {PADDR_SIZE{1'bx}};
    PSTRB   = {PDATA_SIZE/8{1'bx}};
    PWDATA  = {PDATA_SIZE{1'bx}};
    PWRITE  = 1'bx;
    PENABLE = 1'b0;
  endtask


  task automatic read (
    input  [PADDR_SIZE -1:0] address,
    output [PDATA_SIZE -1:0] data
  );
    PSEL    = 1'b1;
    PADDR   = address;
    PSTRB   = {PDATA_SIZE/8{1'bx}};
    PWDATA  = {PDATA_SIZE{1'bx}};
    PWRITE  = 1'b0;
    @(posedge PCLK);

    PENABLE = 1'b1;
    @(posedge PCLK);

    while (!PREADY) @(posedge PCLK);

    data = PRDATA;

    PSEL    = 1'b0;
    PADDR   = {PADDR_SIZE{1'bx}};
    PWRITE  = 1'bx;
    PENABLE = 1'b0;
  endtask

endmodule : apb_master_bfm
