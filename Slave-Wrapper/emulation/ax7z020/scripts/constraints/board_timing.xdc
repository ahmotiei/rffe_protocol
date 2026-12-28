#**************************************************************
# Create Clock
#**************************************************************

create_clock -name {clk_50} -period 20.0 [get_ports {clk_50}]
create_clock -name {rffe_sclock} -period 18.0 -waveform {0 9.0} [get_ports {rffe_sclock}]
create_clock -name {rffe_sdata} -period 18.0 -waveform {0 9.0} [get_ports {rffe_sdata}]

#**************************************************************
# Set Clock Jitter
#**************************************************************

set_input_jitter rffe_sclock 0.10
set_input_jitter rffe_sdata 0.10

# Center-Aligned Double Data Rate Source Synchronous Inputs
#
# For a center-aligned Source Synchronous interface, the clock
# transition is aligned with the center of the data valid window.
# The same clock edge is used for launching and capturing the
# data. The constraints below rely on the default timing
# analysis (setup = 1/2 cycle, hold = 0 cycle).
#
# input                  ____________________
# clock    _____________|                    |_____________
#                       |                    |
#                dv_bre | dv_are      dv_bfe | dv_afe
#               <------>|<------>    <------>|<------>
#          _    ________|________    ________|________    _
# data     _XXXX____Rise_Data____XXXX____Fall_Data____XXXX_
#

set rffe_sclock_period  18.0;            # Period of input clock (full-period)
set dv_bre              5.000;             # Data valid before the rising clock edge
set dv_are              2.000;             # Data valid after the rising clock edge
set dv_bfe              5.000;             # Data valid before the falling clock edge
set dv_afe              2.000;             # Data valid after the falling clock edge

# Input Delay Constraint
set_input_delay -clock rffe_sclock -max [expr $rffe_sclock_period/2 - $dv_bfe] [get_ports rffe_sdata];
set_input_delay -clock rffe_sclock -min $dv_are                                [get_ports rffe_sdata];
set_input_delay -clock rffe_sclock -max [expr $rffe_sclock_period/2 - $dv_bre] [get_ports rffe_sdata] -clock_fall -add_delay;
set_input_delay -clock rffe_sclock -min $dv_afe                                [get_ports rffe_sdata] -clock_fall -add_delay;

# Report Timing Template
# report_timing -rise_from [get_ports rffe_sdata] -max_paths 20 -nworst 2 -delay_type min_max -name src_sync_cntr_ddr_in_rise  -file src_sync_cntr_ddr_in_rise.txt;
# report_timing -fall_from [get_ports rffe_sdata] -max_paths 20 -nworst 2 -delay_type min_max -name src_sync_cntr_ddr_in_fall  -file src_sync_cntr_ddr_in_fall.txt;

#**************************************************************
# Set False Path
#**************************************************************

set_false_path -from [get_ports {btns[*] protocol_select}]
set_false_path -to [get_ports {leds[*] }]

set_clock_groups -asynchronous -group [get_clocks clk_50]
