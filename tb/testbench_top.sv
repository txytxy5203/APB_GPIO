module testbench_top;
    parameter PDATA_SIZE = 8;

    // 时钟和复位
    bit PCLK, PRESETn;
    initial begin
        PCLK = 1'b0;
        forever #10 PCLK = ~PCLK;
    end
    initial begin
        PRESETn = 1;
        #10 PRESETn = 0;
        #32 PRESETn = 1;
    end

    // 接口实例化
    apb_if #(PDATA_SIZE) apb_if_inst (.PCLK(PCLK));
    gpio_if #(PDATA_SIZE) gpio_if_inst (.PCLK(PCLK));

    // DUT
    apb_gpio #(PDATA_SIZE) dut (
        .PRESETn(PRESETn),
        .PCLK   (PCLK),
        .PSEL   (apb_if_inst.PSEL),
        .PENABLE(apb_if_inst.PENABLE),
        .PADDR  (apb_if_inst.PADDR),
        .PWRITE (apb_if_inst.PWRITE),
        .PSTRB  (apb_if_inst.PSTRB),
        .PWDATA (apb_if_inst.PWDATA),
        .PRDATA (apb_if_inst.PRDATA),
        .PREADY (apb_if_inst.PREADY),
        .PSLVERR(apb_if_inst.PSLVERR),
        .irq_o  (gpio_if_inst.irq_o),
        .gpio_i (gpio_if_inst.gpio_i),
        .gpio_o (gpio_if_inst.gpio_o),
        .gpio_oe(gpio_if_inst.gpio_oe)
    );

    // 将接口设置到 config_db
    initial begin
        uvm_config_db #(virtual apb_if)::set(null, "uvm_test_top.env.apb_agent_i.*", "vif", apb_if_inst);
        uvm_config_db #(virtual gpio_if.monitor_input)::set(null, "uvm_test_top.env", "gpio_mon_vif", gpio_if_inst);
        // 也需要 gpio driver 的 vif
        uvm_config_db #(virtual gpio_if.driver)::set(null, "uvm_test_top.env.gpio_agent_i.driver", "vif", gpio_if_inst);
    end

    initial begin
        run_test();
    end
endmodule