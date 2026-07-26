class apb_agent extends uvm_agent;
    // 组件句柄
    apb_driver    driver;
    apb_monitor   monitor;
    uvm_sequencer #(apb_transaction) sequencer;

    `uvm_component_utils(apb_agent)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        // 创建子组件
        driver    = apb_driver::type_id::create("driver", this);
        monitor   = apb_monitor::type_id::create("monitor", this);
        sequencer = uvm_sequencer #(apb_transaction)::type_id::create("sequencer", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        // 将 sequencer 与 driver 连接
        driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction
endclass