# Include only when the optional SPI slave is present.
create_clock -name {spi_clk} -period 10 -waveform {0 5.0} [get_ports {shared_pad[1]}]
create_clock -name {spi_cs} -period 10 -waveform {0 5.0} [get_ports {shared_pad[0]}]
create_generated_clock -divide_by 1 -source [get_ports {shared_pad[1]}] [get_ports {shared_pad[3]}] -name spi_clk_out
set_input_jitter spi_clk 0.10
set_input_jitter spi_cs 0.10
set_input_delay -clock spi_clk -max [expr 10.0 - 5.0] [get_ports {shared_pad[4]}];
set_input_delay -clock spi_clk -min 2.0               [get_ports {shared_pad[4]}];
set_input_delay -clock spi_clk -max [expr 5.0 - 4.5] [get_ports {shared_pad[0]}];
set_input_delay -clock spi_clk -min 0.4              [get_ports {shared_pad[0]}];
set_input_delay -clock spi_clk -max [expr 5.0 - 4.5] [get_ports {shared_pad[0]}] -clock_fall -add_delay;
set_input_delay -clock spi_clk -min 0.4              [get_ports {shared_pad[0]}] -clock_fall -add_delay;
set_output_delay -clock spi_clk_out -max [expr 10.0 - 6.5] [get_ports {shared_pad[2]}];
set_output_delay -clock spi_clk_out -min 0.0               [get_ports {shared_pad[2]}];
set_clock_groups -physically_exclusive -group {spi_clk spi_clk_out spi_cs} -group {rffe_sclock rffe_sdata}
