`timescale 1ns/1ps
module top 
#(
    parameter CLK_IN_KHZ = 100_000, //100 MHz
    parameter SCL_CLK_FREQ_KHZ = 200, //200 khz
    parameter IMG_W = 320, 
    parameter IMG_H = 240, 
    parameter SCALE = 2 
)
(
    input clk,
    input arstn,
    input i_pclk,
    input i_start,
    input [7:0] i_pixel_byte, //from OV7670
    input i_href,
    input i_vsync,

    inout wire io_siod,

    output wire o_xclk,
    output wire o_sioc,
    output wire o_reset,
    output wire o_pwdn,
    output wire o_hsync,
    output wire o_vsync,
    output wire [3:0] o_red,
    output wire [3:0] o_green,
    output wire [3:0] o_blue
);
    localparam DEPTH  = IMG_W * IMG_H;
    localparam ADDR_W = $clog2(DEPTH);

    wire wr_en;
    wire [11:0] pixel_data;
    wire [ADDR_W-1:0] pixel_addr;
    
    vga_top 
    #(
        .CLK_IN_KHZ(CLK_IN_KHZ),
        .SCL_CLK_FREQ_KHZ(SCL_CLK_FREQ_KHZ),
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),
        .SCALE(SCALE),
        .ADDR_W(ADDR_W)
    )
    top_vga 
    (
        .clk(clk),
        .arstn(arstn),
        .i_pclk(i_pclk),
        .i_wr(wr_en),
        .i_wr_addr(pixel_addr),
        .i_wr_data(pixel_data),
        .o_hsync_delay(o_hsync), 
        .o_vsync_delay(o_vsync), 
        .o_red(o_red),
        .o_green(o_green),
        .o_blue(o_blue)
    );

    cam_top 
    #(
        .CLK_IN_KHZ(CLK_IN_KHZ),
        .SCL_CLK_FREQ_KHZ(SCL_CLK_FREQ_KHZ),
        .SCALE(SCALE),
        .ADDR_W(ADDR_W)
    ) 
    top_cam 
    (
        .clk(clk),
        .arstn(arstn),
        .i_pclk(i_pclk),
        .i_start(i_start),
        .i_pixel_byte(i_pixel_byte),
        .i_href(i_href),
        .i_vsync(i_vsync),
        .io_siod(io_siod),
        .o_sioc(o_sioc),
        .o_xclk(o_xclk),
        .o_pixel_data(pixel_data),
        .o_pixel_addr(pixel_addr),
        .o_reset(o_reset),
        .o_pwdn(o_pwdn),
        .o_wr(wr_en)
    );
endmodule
