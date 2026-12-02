`timescale 1ns/1ps
module vga_driver 
#(
    //if frame < 640x480 -> must be scaled to 640x480
    parameter IMG_W  = 320,
    parameter IMG_H  = 240,
    parameter SCALE  = 2,
    parameter ADDR_W = 17
)
(
    input clk, //25mhz
    input arstn,
    input wire [11:0] i_mem_pixel_color,
    input i_active, //not delay
    input i_active_delay,
    //input i_vsync_delay, 
    //input i_hsync_delay,

    output logic [ADDR_W-1: 0] o_mem_read_addr,
    
    output logic [3:0] o_red,
    output logic [3:0] o_green,
    output logic [3:0] o_blue
);

logic [$clog2(SCALE+1)-1:0] sub_x, sub_y;
logic [$clog2(IMG_H+1)-1:0] row_cnt;
logic [ADDR_W-1:0] line_start;

wire line_end = i_active_delay && ~i_active; //detect blanking time

// always_ff @(posedge clk or negedge arstn) begin
//     if(~arstn) begin
//         o_mem_read_addr <= 0;
//     end
//     else begin
//         if(i_active) begin
//             if(o_mem_read_addr == 307199) begin
//                 o_mem_read_addr <= '0;
//             end
//             else begin
//                 o_mem_read_addr <= o_mem_read_addr + 1'b1;
//             end
//         end
//     end
// end

always_ff @(posedge clk or negedge arstn) begin
    if(~arstn) begin
        o_mem_read_addr <= 0;
        line_start <= 0;
        sub_x <= 0;
        sub_y <= 0;
        row_cnt <= 0;
    end
    else if(i_active) begin
        //repeat each pixel SCALE times horizontally
        if(sub_x == SCALE-1) begin
            sub_x <= 0;
            o_mem_read_addr <= o_mem_read_addr + 1'b1;
        end
        else begin
            sub_x <= sub_x + 1'b1;
        end
    end
    else if(line_end) begin
        sub_x <= 0;
        if(sub_y == SCALE-1) begin
            //finished SCALE vga lines of this row -> go to next row
            sub_y <= 0;
            if(row_cnt == IMG_H-1) begin
                row_cnt <= 0;
                o_mem_read_addr <= 0;
                line_start <= 0;
            end
            else begin
                row_cnt <= row_cnt + 1'b1;
                line_start <= o_mem_read_addr; //already points to start of next row
            end
        end
        else begin
            //repeat the same row
            sub_y <= sub_y + 1'b1;
            o_mem_read_addr <= line_start;
        end
    end
end

assign {o_red, o_green, o_blue} = (i_active_delay) ? {i_mem_pixel_color[11:8], i_mem_pixel_color[7:4], i_mem_pixel_color[3:0]} : 12'h000;
endmodule