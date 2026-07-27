class coverage extends uvm_subscriber #(apb_transaction);
    `uvm_component_utils(coverage)

    covergroup cg;
        // 地址覆盖
        addr_cp: coverpoint trans.paddr;
        // 读/写覆盖
        rw_cp: coverpoint trans.pwrite;
        // 数据覆盖
        data_cp: coverpoint trans.pwdata;
        // 交叉覆盖：地址 x 读写
        cross addr_cp, rw_cp;
    endgroup

    apb_transaction trans;

    function new(string name, uvm_component parent);
        super.new(name, parent);
        cg = new;
    endfunction

    function void write(apb_transaction t);
        trans = t;
        cg.sample();
    endfunction
endclass