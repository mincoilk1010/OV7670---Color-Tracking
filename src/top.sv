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
    input i_sw_mode, //switch mask and normal mode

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
    localparam [7:0] Y_MIN  = 8'd30,  Y_MAX  = 8'd255;
    localparam [7:0] CB_MIN = 8'd0,   CB_MAX = 8'd120;
    localparam [7:0] CR_MIN = 8'd160, CR_MAX = 8'd255;
    
    localparam DEPTH  = IMG_W * IMG_H;
    localparam ADDR_W = $clog2(DEPTH);

    wire wr_en;
    wire [11:0] pixel_data;
    wire [ADDR_W-1:0] pixel_addr;

    wire [7:0] y, cb, cr;
    wire hit;

    RGB_to_YCbCr RGB_to_YCbCr_cnv (
        .i_rgb(pixel_data),
        .o_y(y), 
        .o_cb(cb), 
        .o_cr(cr)
    );

    color_thresh u_thr (
    .i_y(y), 
    .i_cb(cb), 
    .i_cr(cr),
    .i_y_min(Y_MIN),   
    .i_y_max(Y_MAX),
    .i_cb_min(CB_MIN), 
    .i_cb_max(CB_MAX),
    .i_cr_min(CR_MIN), 
    .i_cr_max(CR_MAX),
    .o_hit(hit)
    );
               
    logic sw_q1, sw_q2;
    always @(posedge i_pclk) {sw_q2, sw_q1} <= {sw_q1, i_sw_mode};
    wire sw_mode_sync = sw_q2;

    wire [11:0] disp_pix = sw_mode_sync ? (hit ? 12'hFFF : 12'h000) : pixel_data;
    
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
        .i_wr_data(disp_pix),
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
