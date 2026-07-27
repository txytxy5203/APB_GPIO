class apb_gpio_env extends uvm_env;
    apb_agent    apb_agent_i;
    scoreboard   sb;
    coverage     cov;

    // GPI 虚拟接口（用于 clock_tick）
    virtual gpio_if.monitor_input gpio_mon_vif;

    `uvm_component_utils(apb_gpio_env)

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        apb_agent_i = apb_agent::type_id::create("apb_agent_i", this);
        sb          = scoreboard::type_id::create("sb", this);
        cov         = coverage::type_id::create("cov", this);

        if (!uvm_config_db #(virtual gpio_if.monitor_input)::get(this, "", "gpio_mon_vif", gpio_mon_vif))
            `uvm_fatal("NO_GPIO_VIF", "Did not get gpio monitor vif!")
    endfunction

    function void connect_phase(uvm_phase phase);
        // 将 APB monitor 的分析端口连接到 scoreboard 和 coverage
        apb_agent_i.monitor.apb_ap.connect(sb.apb_export);
        apb_agent_i.monitor.apb_ap.connect(cov.analysis_export);
    endfunction

    task run_phase(uvm_phase phase);
        // 每个时钟周期更新参考模型的输入
        forever begin
            @(posedge gpio_mon_vif.PCLK);
            sb.ref_model.clock_tick(gpio_mon_vif.gpio_i); // 注意：gpio_mon_vif 是 monitor modport，只有 input？我们需要能读取 gpio_i
        end
    endtask
endclass