class gpio_monitor extends uvm_monitor;
    virtual gpio_if.monitor vif;

    uvm_analysis_port #(gpio_transaction) analysis_port;
    `uvm_component_utils(gpio_monitor)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        analysis_port = new("analysis_port", this);
    endfunction

    function void build_phase(uvm_phase phase);
        if (!uvm_config_db #(virtual gpio_if)::get(this, "", "vif", vif))
            `uvm_fatal("NO_VIF", "Did not get gpio_if!")
    endfunction

    // 核心监视逻辑
    task run_phase(uvm_phase phase);
        // 存储上一拍的数值
        logic [7:0] prev_gpio_o;
        logic [7:0] prev_gpio_oe;
        logic       prev_irq_o;
        // 初始化高阻值 确保第一拍一定会触发发送
        prev_gpio_o = 'z;
        prev_gpio_oe = 'z;
        prev_irq_o = 1'bz;

        forever begin
            @(posedge vif.PCLK);
            if (vif.gpio_o !== prev_gpio_o || vif.gpio_oe !== prev_gpio_oe || vif.irq_o !== prev_irq_o) begin
                // 创建一个包裹   装下当前的输出状态
                gpio_transaction trans = gpio_transaction::type_id::create("trans");
                trans.gpio_o_value = vif.gpio_o;
                trans.gpio_oe_value = vif.gpio_oe;
                trans.irq_o_value = vif.irq_o;
                // 打印日志（方便调试）
                `uvm_info("GPMON", $sformatf("GPIO Changed: O=%0d, OE=%0d, IRQ=%0d", 
                    trans.gpio_o_value, trans.gpio_oe_value, trans.irq_o_value), UVM_MEDIUM)
                // 发送包裹
                analysis_port.write(trans);
                // 更新上一拍的数值
                prev_gpio_o = vif.gpio_o;
                prev_gpio_oe = vif.gpio_oe;
                prev_irq_o = vif.irq_o;
            end
        end        
    endtask 
endclass