# Clock constraints for the AXI and accelerator clock domains.

create_clock -period 10.000 -name s_axi_aclk [get_ports s_axi_aclk]
create_clock -period 10.000 -name core_clk   [get_ports core_clk]
set_clock_groups -asynchronous \
    -group [get_clocks s_axi_aclk] \
    -group [get_clocks core_clk]
