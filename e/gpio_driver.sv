class gpio_driver extends uvm_driver #(gpio_transaction);
    

    virtual gpio_if.driver vif;

    `uvm_component_utils(gpio_driver)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
            if (!uvm_config_db #(virtual gpio_if)::get(this, "", "vif", vif))
            `uvm_fatal("NO_VIF", "Did not get gpio_if!")
    endfunction

    // 和 apb_driver 类似，永不停歇的流水线
    task run_phase(uvm_phase phase);
        forever begin
            seq_item_port.get_next_item(req);
            drive_transaction(req);
            seq_item_port.item_done();
        end
    endtask

    task drive_transaction(gpio_transaction trans);
        @(posedge vif.PCLK);
        // 给值  非阻塞赋值
        vif.gpio_i  <= trans.gpio_i_value;
        // 已经约束了wait_cycles的范围 不会为0 所以这里可以直接使用
        repeat(trans.wait_cycles) @(posedge vif.PCLK);       
    endtask