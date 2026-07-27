class scoreboard extends uvm_scoreboard;
    reference_model ref_model;
    uvm_analysis_imp #(apb_transaction, scoreboard) apb_export;

    `uvm_component_utils(scoreboard)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        apb_export = new("apb_export", this);
        ref_model = reference_model::type_id::create("ref_model", this);
    endfunction

    function void build_phase(uvm_phase phase);
        ref_model.reset();
    endfunction

    // 接收 APB 事务
    function void write(apb_transaction trans);
        if (trans.pwrite) begin
            // 写操作：更新参考模型
            ref_model.write(trans.paddr, trans.pwdata, trans.pstrb);
        end else begin
            // 读操作：预测期望值并与实际值比较
            bit [7:0] expected = ref_model.read(trans.paddr);
            if (expected !== trans.prdata) begin
                `uvm_error("SCOREBOARD", $sformatf("Read mismatch: addr=%0d, expected=0x%h, got=0x%h",
                    trans.paddr, expected, trans.prdata))
            end else begin
                `uvm_info("SCOREBOARD", $sformatf("Read OK: addr=%0d, data=0x%h", trans.paddr, expected), UVM_MEDIUM)
            end
        end
    endfunction
endclass