`timescale 1ns/1ps

module cam_top 
#(
    parameter CLK_IN_KHZ = 100_000, //100 MHz
    parameter SCL_CLK_FREQ_KHZ = 200, //200 khz
    //parameter IMG_W = 320, // độ rộng ảnh lưu trong BRAM
    //parameter IMG_H = 240, // độ cao ảnh lưu trong BRAM
    parameter SCALE = 2, // hệ số phóng to khi hiển thị
    parameter ADDR_W = 17
)
(
    input wire clk,
    input wire arstn,
    input wire i_pclk,
    input wire i_start,
    input wire [7:0] i_pixel_byte,
    input wire i_href,
    input wire i_vsync,


    inout wire io_siod,
    
    output wire o_sioc,
    output wire o_xclk,
    output wire [11:0] o_pixel_data,
    output wire [ADDR_W-1:0] o_pixel_addr,
    //output wire o_pclk,
    output wire o_reset,
    output wire o_pwdn,

    output wire o_wr //wr_en for BRAM
);

wire config_done;
wire config_start;

debounce 
#(
    .CLK_IN_KHZ(CLK_IN_KHZ)
)
btn_debounce
(
    .clk(clk),
    .arstn(arstn),
    .i_in(i_start),
    .o_out(config_start)
);

cam_init 
#(
    .CLK_IN_KHZ(CLK_IN_KHZ),
    .SCL_CLK_FREQ_KHZ(SCL_CLK_FREQ_KHZ)
)
configure_cam
(
    .clk(clk),
    .arstn(arstn),
    .i_config_start(config_start),
    .o_scl(o_sioc),
    .o_config_done(config_done),
    .io_sda(io_siod)
);

cam_capture
#(
    .SCALE(SCALE),
    .ADDR_W(ADDR_W)
) 
camera_capture 
(
    .pclk(i_pclk),
    .arstn(arstn),
    .i_config_done(config_done),
    .i_pixel_byte(i_pixel_byte),
    .i_href(i_href),
    .i_vsync(i_vsync),
    .o_pixel_data(o_pixel_data), 
    .o_pixel_addr(o_pixel_addr),
    .o_wr(o_wr)
);

clk_div xclk_generator (
    .clk_in(clk),
    .arstn(arstn),
    .clk_out(o_xclk)
);

//assign o_pclk = i_pclk;
assign o_reset = 1'b1;
assign o_pwdn = 1'b0;

endmodule