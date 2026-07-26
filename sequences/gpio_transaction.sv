// 外部世界发给GPIO的物理信号
class gpio_transaction extends uvm_sequence_item;
    rand bit [7:0] gpio_i_value;
    rand int       wait_cycles;  // 等待多少个时钟周期再改变

    constraint wait_range { wait_cycles inside {[1:10]}; }

    `uvm_object_utils_begin(gpio_transaction)
        `uvm_field_int(gpio_i_value, UVM_ALL_ON)
        `uvm_field_int(wait_cycles, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "gpio_transaction");
        super.new(name);
    endfunction
endclass