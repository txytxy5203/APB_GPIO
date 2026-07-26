// 泛型
class apb_driver extends uvm_driver #(apb_transaction);
    virtual apb_if.master vif;

    `uvm_component_utils(apb_driver)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        if (!uvm_config_db #(virtual apb_if)::get(this, "", "vif", vif))
            `uvm_fatal("NO_VIF", "Did not get apb_if!")
    endfunction

    // 永不停歇的流水线 
    // 
    task run_phase(uvm_phase phase);
        forever begin
            // Driver 停下来等着 如果 Sequence（上层）还没发包裹，它就挂在这里不动
            seq_item_port.get_next_item(req);
            // Sequence 终于扔过来一个包裹（req），Driver 马上拆开
            // 按照 APB 协议把引脚电平变了（拉高 PSEL、赋值 PADDR...）
            drive_transaction(req);
            // 干完了 通知 Sequence
            seq_item_port.item_done();
        end
    endtask

    task drive_transaction(apb_transaction trans);
        // 等待 PCLK 上升沿
        @(posedge vif.PCLK);
        // Phase1: Setup
        vif.PSEL    <= 1'b1;
        vif.PENABLE <= 1'b0;
        vif.PADDR   <= trans.paddr;
        vif.PWRITE  <= trans.pwrite;
        vif.PWDATA  <= trans.pwdata;
        vif.PSTRB   <= trans.pstrb;

        if (trans.pwrite) begin
            // 写操作
            @(posedge vif.PCLK);
            vif.PENABLE <= 1'b1;
            @(posedge vif.PCLK);
            // 完成传输
            vif.PSEL    <= 1'b0;
            vif.PENABLE <= 1'b0;
        end else begin
            // 读操作
            @(posedge vif.PCLK);
            vif.PENABLE <= 1'b1;
            @(posedge vif.PCLK);
            // 读数据在 PRDATA 上已经有效
            trans.prdata = vif.PRDATA;  // 我们需要在 trans 中添加 prdata 字段
            vif.PSEL    <= 1'b0;
            vif.PENABLE <= 1'b0;
        end
    endtask
endclass