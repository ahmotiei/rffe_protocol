set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

set_property IOSTANDARD LVCMOS33 [get_ports {clk_50}]
set_property PACKAGE_PIN U18 [get_ports {clk_50}]

set_property IOSTANDARD LVCMOS33 [get_ports {protocol_select}]
# J20.10
set_property PACKAGE_PIN T10 [get_ports {protocol_select}]
set_property PULLUP true [get_ports {protocol_select}]

set_property IOSTANDARD LVCMOS33 [get_ports {rffe_sclock}]
# J20.12
set_property PACKAGE_PIN U14 [get_ports {rffe_sclock}]

set_property IOSTANDARD LVCMOS33 [get_ports {rffe_sdata}]
# J20.11
set_property PACKAGE_PIN U15 [get_ports {rffe_sdata}]
# set_property CLOCK_DEDICATED_ROUTE FALSE [get_nets {SDATA_IOBUF_inst/O}]

set_property IOSTANDARD LVCMOS33 [get_ports {shared_pad[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {shared_pad[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {shared_pad[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {shared_pad[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {shared_pad[4]}]
# J20.13
set_property PACKAGE_PIN P19 [get_ports {shared_pad[0]}]
# J20.14
set_property PACKAGE_PIN N18 [get_ports {shared_pad[1]}]
# J20.15
set_property PACKAGE_PIN R17 [get_ports {shared_pad[2]}]
# J20.16
set_property PACKAGE_PIN R16 [get_ports {shared_pad[3]}]
# J20.17
set_property PACKAGE_PIN P15 [get_ports {shared_pad[4]}]

set_property PULLDOWN TRUE [get_ports {shared_pad[0]}]
set_property PULLDOWN TRUE [get_ports {shared_pad[1]}]
set_property PULLDOWN TRUE [get_ports {shared_pad[2]}]
set_property PULLDOWN TRUE [get_ports {shared_pad[3]}]
set_property PULLDOWN TRUE [get_ports {shared_pad[4]}]


set_property IOSTANDARD LVCMOS33 [get_ports {leds[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {leds[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {leds[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {leds[0]}]
set_property PACKAGE_PIN J14 [get_ports {leds[0]}]
set_property PACKAGE_PIN K14 [get_ports {leds[1]}]
set_property PACKAGE_PIN J18 [get_ports {leds[2]}]
set_property PACKAGE_PIN H18 [get_ports {leds[3]}]

set_property IOSTANDARD LVCMOS33 [get_ports {btns[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {btns[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {btns[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {btns[0]}]
set_property PACKAGE_PIN M15 [get_ports {btns[0]}]
set_property PACKAGE_PIN M14 [get_ports {btns[1]}]
set_property PACKAGE_PIN L17 [get_ports {btns[2]}]
set_property PACKAGE_PIN L16 [get_ports {btns[3]}]

