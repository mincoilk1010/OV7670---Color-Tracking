`timescale 1ns/1ps

module vga_top_tb;

    localparam IMG_W  = 320;
    localparam IMG_H  = 240;
    localparam SCALE  = 2;
    localparam ADDR_W = $clog2(IMG_W*IMG_H);
    localparam DEPTH  = IMG_W*IMG_H;
    localparam FRAMES_CHECK = 2;

    reg  clk = 1'b0, pclk = 1'b0, arstn;
    reg  wr = 1'b0;
    reg  [ADDR_W-1:0] wr_addr = 0;
    reg  [11:0]       wr_data = 0;
    wire hsync, vsync;
    wire [3:0] red, green, blue;

    vga_top #(.IMG_W(IMG_W), .IMG_H(IMG_H), .SCALE(SCALE), .ADDR_W(ADDR_W)) DUT (
        .clk(clk), .arstn(arstn), .i_pclk(pclk),
        .i_wr(wr), .i_wr_addr(wr_addr), .i_wr_data(wr_data),
        .o_hsync_delay(hsync), .o_vsync_delay(vsync),
        .o_red(red), .o_green(green), .o_blue(blue)
    );

    always #5  clk  = ~clk;      // 100 MHz
    always #20 pclk = ~pclk;     // 25 MHz, doc lap voi clock VGA

    wire vclk = DUT.clk_25Mhz;
    reg  check_en = 1'b0;

    function [11:0] pix(input integer idx);
        reg [31:0] x;
        begin
            x = (idx + 1) * 32'h9E3779B1;
            pix = x[31:20];
        end
    endfunction

    // BRAM[a] = pix(a); moi pixel BRAM hien thi thanh khoi SCALE x SCALE
    function [11:0] exp_pix(input integer row, input integer col);
        begin
            exp_pix = pix((row/SCALE)*IMG_W + (col/SCALE));
        end
    endfunction

    `include "/home/minh-bui/Desktop/OV7670 - Color tracking/sim/vga_monitor.svh"

    initial begin
        if ($test$plusargs("dump")) begin
            $dumpfile("sim/vga_top.vcd");
            $dumpvars(1, vga_top_tb);
        end
    end

    initial begin: WATCHDOG
        #200_000_000;
        $display("ERROR! Timeout");
        $finish;
    end

    integer a;
    initial begin: MAIN
        arstn = 1'b0;
        repeat (10) @(posedge clk);
        arstn = 1'b1;
        repeat (10) @(posedge clk);

        $display("[%0t] nap BRAM (%0d pixel)", $time, DEPTH);
        for (a = 0; a < DEPTH; a = a + 1) begin
            @(negedge pclk);
            wr = 1'b1; wr_addr = a; wr_data = pix(a);
        end
        @(negedge pclk) wr = 1'b0;

        $display("[%0t] bat dau kiem tra VGA", $time);
        check_en = 1'b1;
        wait (frames_checked >= FRAMES_CHECK);
        check_en = 1'b0;

        $display("-----------------------------------------");
        $display("pixels checked : %0d", px_cnt);
        $display("sync errors    : %0d", err_sync);
        $display("pixel errors   : %0d", err_pix);
        $display("blank errors   : %0d", err_blank);
        if (err_sync + err_pix + err_blank == 0) $display("SUCCESS!");
        else                                     $display("FAIL!");
        $finish;
    end
endmodule