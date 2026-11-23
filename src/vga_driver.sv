module vga_driver (
    input clk, //25mhz
    input arstn,
    input wire [11:0] i_mem_pixel_color,
    input i_active, //not delay
    input i_active_delay,
    //input i_vsync_delay, 
    //input i_hsync_delay,

    output logic [18: 0] o_mem_read_addr,
    
    output logic [3:0] o_red,
    output logic [3:0] o_green,
    output logic [3:0] o_blue
);

always_ff @(posedge clk or negedge arstn) begin
    if(~arstn) begin
        o_mem_read_addr <= 0;
    end
    else begin
        if(i_active) begin
            if(o_mem_read_addr == 307199) begin
                o_mem_read_addr <= '0;
            end
            else begin
                o_mem_read_addr <= o_mem_read_addr + 1'b1;
            end
        end
    end
end

assign {o_red, o_green, o_blue} = (i_active_delay) ? {i_mem_pixel_color[11:8], i_mem_pixel_color[7:4], i_mem_pixel_color[3:0]} : 12'h000;
endmodule