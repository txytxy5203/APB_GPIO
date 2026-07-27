class directed_test extends base_test;
    `uvm_component_utils(directed_test)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
        uvm_sequencer #(apb_transaction) seqr = env.apb_agent_i.sequencer;
        apb_transaction trans;

        phase.raise_objection(this);

        // 1. 复位检查（读所有寄存器应为0）
        // 由于 scoreboard 比较读操作，我们发起读事务
        // 使用 sequence 更规范，这里直接创建 driver 任务？
        // 为简单，我们直接用 sequence 式发送，但需要创建一个 sequence。
        // 我们稍后创建 sequence 文件。

        phase.drop_objection(this);
    endtask
endclass