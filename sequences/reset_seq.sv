class reset_seq extends uvm_sequence #(apb_transaction);
    `uvm_object_utils(reset_seq)

    function new(string name = "reset_seq");
        super.new(name);
    endfunction

    task body();
        apb_transaction trans;
        // 读所有 9 个寄存器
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