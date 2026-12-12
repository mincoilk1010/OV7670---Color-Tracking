`timescale 1ns/1ps
module top 
#(
    parameter CLK_IN_KHZ = 100_000, //100 MHz
    parameter SCL_CLK_FREQ_KHZ = 200, //200 khz
    parameter IMG_W = 320, 
    parameter IMG_H = 240, 
    parameter SCALE = 2,
    parameter STEP = 1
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
    input [2:0] i_sel, //select YCrBr channel to change value (Eg Y_MAX, Y_MIN, Cr_MIN, Cr_MAX,...)
    input i_btn_up,
    input i_btn_dwn,

    inout wire io_siod,

    output wire o_xclk,
    output wire o_sioc,
    output wire o_reset,
    output wire o_pwdn,
    output wire o_hsync,
    output wire o_vsync,
    //output wire o_led_dbg,
    output wire [3:0] o_red,
    output wire [3:0] o_green,
    output wire [3:0] o_blue,
    output wire [7:0] o_disp
);  
    localparam DEPTH  = IMG_W * IMG_H;
    localparam ADDR_W = $clog2(DEPTH);

    wire wr_en;
    wire [11:0] pixel_data;
    wire [ADDR_W-1:0] pixel_addr;

    wire [7:0] y, cb, cr;
    wire hit;
    //assign o_led_dbg = i_sw_mode;
    
    wire btn_up;
    wire btn_dwn;

    debounce btn_up_debounce(
        .clk(clk),
        .arstn(arstn),
        .i_in(i_btn_up),
        .o_out(btn_up)
    );

    debounce btn_dwn_debounce(
        .clk(clk),
        .arstn(arstn),
        .i_in(i_btn_dwn),
        .o_out(btn_dwn)
    );

    wire [7:0] y_min, y_max, cb_min, cb_max, cr_min, cr_max;
    thresh_ctrl 
    #(
        .STEP(STEP)
    )
    thresholding_ctrl 
    (
        .pclk(i_pclk),
        .arstn(arstn),
        .i_sel(i_sel), 
        .i_btn_up(btn_up), 
        .i_btn_dwn(btn_dwn),

        .o_y_min(y_min),
        .o_y_max(y_max), 
        .o_cb_min(cb_min), 
        .o_cb_max(cb_max), 
        .o_cr_min(cr_min), 
        .o_cr_max(cr_max),
        .o_disp(o_disp)
    );

    RGB_to_YCbCr RGB_to_YCbCr_cnv (
        .i_rgb(pixel_data),
        .o_y(y), 
        .o_cb(cb), 
        .o_cr(cr)
    );

    color_thresholding u_thr (
    .i_y(y), 
    .i_cb(cb), 
    .i_cr(cr),
    .i_y_min(y_min),   
    .i_y_max(y_max),
    .i_cb_min(cb_min), 
    .i_cb_max(cb_max),
    .i_cr_min(cr_min), 
    .i_cr_max(cr_max),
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
