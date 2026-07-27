interface gpio_if #(parameter PDATA_SIZE = 8) (input bit PCLK);
    logic [PDATA_SIZE-1:0]  gpio_i;
    logic [PDATA_SIZE-1:0]  gpio_o;
    logic [PDATA_SIZE-1:0]  gpio_oe;    // 使能
    logic                   irq_o;      // 中断

    modport driver (
        output gpio_i
    );
    modport monitor(
        input gpio_o, gpio_oe, irq_o 
    );

    modport monitor_input (
        input  gpio_i, gpio_o, gpio_oe, irq_o
    );
endinterface