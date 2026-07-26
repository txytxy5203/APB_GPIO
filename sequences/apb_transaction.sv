// 一个继承uvm_sequence_item的class 理解成一个快递专用纸箱就行
// CPU发给GPIO的控制命令
class apb_transaction extends uvm_sequence_item;
    // rand 关键字：告诉仿真器：“这个变量是可以被随机化的”。
    // 当你调用 req.randomize() 时，仿真器会按规则自动帮你填值。
    rand bit [3:0] paddr;
    rand bit       pwrite;  // 1=write, 0=read
    rand bit [7:0] pwdata;  // 假设 PDATA_SIZE=8
    rand bit [0:0] pstrb;   // 8位数据时只有1个字节选通

    // 读回的数据（由 monitor 或 driver 填充）
    bit [7:0] prdata;


    // 这是 UVM 最强大的地方。你在 GPIO 项目里写 for (int d=0; d<256; d++) 是穷举 
    // 而这里你写 paddr inside {[0:8]} 是智能随机——仿真器会在 0~8 之间随机跳，而不是死板地按顺序跑
    // 如果后面你写 constraint paddr == 3;，随机就会锁定在 3，这叫重载约束，验证环境会变得极其灵活
    // 约束：地址范围 0~8
    constraint addr_range { paddr inside {[0:8]}; }

    // 旧 test.sv：你要手动写 apb_mst_bfm.write(0x0, data)
    // 新 UVM：你把 paddr=0x0, pwrite=1, pwdata=0xAA 塞进这个包裹
    // Driver 会自动把包裹拆开，变成引脚上的时序

    // UVM 注册宏
    `uvm_object_utils_begin(apb_transaction)
        `uvm_field_int(paddr, UVM_ALL_ON)
        `uvm_field_int(pwrite, UVM_ALL_ON)
        `uvm_field_int(pwdata, UVM_ALL_ON)
        `uvm_field_int(pstrb, UVM_ALL_ON)
        `uvm_field_int(prdata, UVM_ALL_ON)
    `uvm_object_utils_end

    // 构造
    function new(string name = "apb_transaction");
        super.new(name);
    endfunction
endclass