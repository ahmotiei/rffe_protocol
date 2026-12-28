# Source after creating the Vivado project. Use a distinct IP name so
# an existing SPI ila_0 is never reconfigured.
if {![llength [get_ips -quiet rffe_ila]]} {
    create_ip -name ila -vendor xilinx.com -library ip -module_name rffe_ila
}
set monitor_ip [get_ips rffe_ila]
set_property CONFIG.C_NUM_OF_PROBES 26 $monitor_ip
set monitor_config [list CONFIG.C_DATA_DEPTH 1024 CONFIG.C_EN_STRG_QUAL 1]
for {set i 0} {$i < 26} {incr i} {
    lappend monitor_config CONFIG.C_PROBE${i}_WIDTH [expr {$i < 24 ? 36 : 1}]
}
set_property -dict $monitor_config $monitor_ip
generate_target all $monitor_ip
