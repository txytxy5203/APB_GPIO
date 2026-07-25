// interface 其实就是定义了有哪些线
interface apb_if #(parameter PDATA_SIZE = 8) (input bit PCLK);
    // 信号声明
    logic                     PRESETn;
    logic                     PSEL;
    logic                     PENABLE;
    logic [3:0]               PADDR;
    logic                     PWRITE;
    logic [PDATA_SIZE-1:0]    PWDATA;
    logic [PDATA_SIZE-1:0]    PRDATA;
    logic                     PREADY;
    logic                     PSLVERR;
    logic [PDATA_SIZE/8-1:0]  PSTRB;


    // modport 定义同一根线 在不同的人眼里是什么方向
    // 驱动时序控制（modport）
    modport master (
        output PSEL, PENABLE, PADDR, PWRITE, PWDATA, PSTRB,
        input  PRDATA, PREADY, PSLVERR,
        inout  PRESETn
    );

    modport slave (
        input  PSEL, PENABLE, PADDR, PWRITE, PWDATA, PSTRB,
        output PRDATA, PREADY, PSLVERR,
        inout  PRESETn
    );

    // 监视接口（供 monitor 使用）
    modport monitor (
        input PSEL, PENABLE, PADDR, PWRITE, PWDATA, PRDATA, PREADY, PSLVERR, PSTRB
    );
endinterface