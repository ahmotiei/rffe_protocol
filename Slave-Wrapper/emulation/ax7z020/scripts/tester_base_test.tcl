source ../scripts/tester_base_common.tcl

launch_runs impl_1 -to_step write_bitstream -jobs 20

wait_on_runs -timeout 85 -exit_condition ALL synth_1 impl_1

open_run impl_1

set slack [get_property SLACK [get_timing_paths]]

puts "Slack is $slack"

if { $slack < 0 } {
exit 1
} else {
exit 0
}
