class apb_monitor extends uvm_monitor;
    // virtual interface 
    virtual apb_if.monitor vif;
    // 这是 UVM 中TLM（事务级建模）通信的核心组件
    // 你可以把它想象成一个“单向的、广播式的快递站”
    // Monitor 就像是路边的“监控摄像头”。apb_ap 就是摄像头连着的那根网线——摄像头（Monitor）
    // 把拍到的画面（Transaction）顺着网线（Analysis Port）推给监控室（Scoreboard）
    uvm_analysis_port #(apb_transaction) apb_ap;

    `uvm_component_utils(apb_monitor)

    function new(string name, uvm_component parent);
        super.new(name, parent);
        apb_ap = new("apb_ap", this);
    endfunction

    // 和 Driver 完全一样的动作：从 UVM 的全局数据库里
    // 把顶层 testbench_top 塞进去的 apb_if 指针拽出来，赋值给本地的 vif
    function void build_phase(uvm_phase phase);
        if (!uvm_config_db #(virtual apb_if)::get(this, "", "vif", vif))
            `uvm_fatal("NO_VIF", "Did not get apb_if!")
    endfunction

    // 摄像头一直开机录像
    task run_phase(uvm_phase phase);
        forever begin
            // 盯住时钟边沿
            @(posedge vif.PCLK);
            // 监测到 PSEL 高且 PENABLE 高（只看有效传输周期）
            if (vif.PSEL && vif.PENABLE) begin
                apb_transaction trans = apb_transaction::type_id::create("trans");
                
                // 抓拍现场的地址、方向、数据
                trans.paddr  = vif.PADDR;
                trans.pwrite = vif.PWRITE;
                trans.pwdata = vif.PWRITE ? vif.PWDATA : vif.PRDATA;
                trans.pstrb  = vif.PSTRB;
                
                // 打印日志
                `uvm_info("APBMON", $sformatf("Addr=%0d, Write=%0d, Data=%0d", 
                    trans.paddr, trans.pwrite, trans.pwdata), UVM_MEDIUM)
                
                // 把包裹塞进网线 发射出去
                    apb_ap.write(trans);
            end
        end
    endtask
endclass