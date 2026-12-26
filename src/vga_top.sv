module vga_top 
#(
    parameter CLK_IN_KHZ = 100_000,
    parameter SCL_CLK_FREQ_KHZ = 200,
    parameter IMG_W = 320,
    parameter IMG_H = 240,
    parameter SCALE = 2,
    parameter ADDR_W = 17
)
(
    input clk,
    input arstn,
    input i_pclk,
    input i_wr,
    input [ADDR_W-1:0] i_wr_addr,
    input [11:0] i_wr_data,
    output logic o_hsync_delay, //1clk
    output logic o_vsync_delay, //1clk
    output [3:0] o_red,
    output [3:0] o_green,
    output [3:0] o_blue
);
    wire clk_25Mhz;
    wire active;
    wire hsync, vsync;
    wire [ADDR_W-1:0] bram_read_addr;
    wire [11:0] mem_pixel_color;
    logic active_delay;

    localparam DEPTH  = IMG_W * IMG_H;

    initial begin
        if(IMG_W*SCALE != 640 || IMG_H*SCALE != 480)
            $error("IMG_W*SCALE must be 640 and IMG_H*SCALE must be 480");
    end

    wire [ADDR_W-1:0] pixel_addr;  

    clk_div  
    #(
        .FREQ_IN(100),
        .FREQ_OUT(25)
    )
    clock_divider 
    (
        .clk_in(clk),
        .arstn(arstn),
        .clk_out(clk_25Mhz)
    );

    vga_timing timing (
        .clk(clk_25Mhz),
        .arstn(arstn),
        .hsync(hsync),
        .vsync(vsync),
        .active(active)
    );

    mem_bram 
    #(
        .ADDR_W(ADDR_W),
        .DEPTH(DEPTH)
    )
    bram (
        .i_wclk(i_pclk),
        .i_wr(i_wr),
        .i_wr_addr(i_wr_addr),
        .i_wr_data(i_wr_data),  
        .i_rclk(clk_25Mhz),
        .i_rd_addr(bram_read_addr),
        .o_rd_data(mem_pixel_color)
    );

    vga_driver 
    #(
        .IMG_W(IMG_W),
        .IMG_H(IMG_H),
        .SCALE(SCALE),
        .ADDR_W(ADDR_W)
    )
    vga_driver_final (
        .clk(clk_25Mhz),
        .arstn(arstn),
        .i_mem_pixel_color(mem_pixel_color),
        .i_active(active),  
        .i_active_delay(active_delay),
        .o_mem_read_addr(bram_read_addr),
        .o_red(o_red),
        .o_green(o_green),
        .o_blue(o_blue)
    );

    //active_delay, hsync_delay, vsync_delay
    always @(posedge clk_25Mhz or negedge arstn) begin
        if(~arstn) begin
            active_delay <= 1'b0;
            o_hsync_delay <= 1'b1;
            o_vsync_delay <= 1'b1;
        end
        else begin
            active_delay <= active;
            o_hsync_delay <= hsync;
            o_vsync_delay <= vsync;
        end
    end
endmodule