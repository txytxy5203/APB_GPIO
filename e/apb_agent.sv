// uvm_agent 有一个内置变量 is_active，表示该 agent 是否处于 active 模式
// active 模式下，agent 会创建 driver 和 sequencer；
// passive 模式下，agent 只创建 monitor。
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
        // UVM中的工厂模式
        driver    = apb_driver::type_id::create("driver", this);
        monitor   = apb_monitor::type_id::create("monitor", this);
        sequencer = uvm_sequencer #(apb_transaction)::type_id::create("sequencer", this);
    endfunction

    function void connect_phase(uvm_phase phase);
        // 将 sequencer 与 driver 连接
        // seq_item_port 是 Driver 上的“插头”，seq_item_export 是 Sequencer 上的“插座”。connect 把这两者连接了起来。
        // 连接后的作用：当 Sequencer 从 Sequence 那里拿到一个 apb_transaction 包裹时，它就通过这根“管道”把包裹传给 Driver
        // Driver 在 run_phase 里的 get_next_item(req) 就能立刻拿到数据。
        // 记住这个黄金搭档：Sequencer 负责“生产”包裹，Driver 负责“消耗”包裹，Connect_phase 负责把传送带搭起来。
        driver.seq_item_port.connect(sequencer.seq_item_export);
    endfunction
endclass