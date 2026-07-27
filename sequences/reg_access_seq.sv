class reg_access_seq extends uvm_sequence #(apb_transaction);
    `uvm_object_utils(reg_access_seq)

    function new(string name = "reg_access_seq");
        super.new(name);
    endfunction

    task body();
        apb_transaction trans;
        // 随机写所有可写寄存器，然后读回检查（scoreboard 会自动比较）
        for (int addr=0; addr<=8; addr++) begin
            if (addr != 3) begin // INPUT 是只读，不写
                trans = apb_transaction::type_id::create("trans");
                trans.pwrite = 1;
                trans.paddr  = addr;
                trans.pwdata = $random;
                trans.pstrb  = 1;
                start_item(trans);
                finish_item(trans);
            end
        end
        // 然后再读一遍所有寄存器
        for (int addr=0; addr<=8; addr++) begin
            trans = apb_transaction::type_id::create("trans");
            trans.pwrite = 0;
            trans.paddr  = addr;
            trans.pstrb  = 1;
            start_item(trans);
            finish_item(trans);
        end
    endtask
endclass