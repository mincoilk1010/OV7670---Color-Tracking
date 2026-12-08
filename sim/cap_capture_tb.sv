`timescale 1ns/1ps

module cam_capture_tb;

    localparam SCALE  = 2;               // doi cung voi ADDR_W cho khop
    localparam ADDR_W = 17;              // 320x240 -> 17, 160x120 -> 15
    localparam IMG_W  = 640 / SCALE;
    localparam NROWS  = 8;               // so dong camera gui moi khung (chia het cho SCALE)
    localparam EXP_WR = (NROWS / SCALE) * IMG_W;
    localparam real T_CLK = 41.67;

    reg         pclk = 1'b0;
    reg         arstn, config_done, href, vsync;
    reg  [7:0]  pbyte;
    wire [11:0]        data;
    wire [ADDR_W-1:0]  addr;
    wire               wr;

    cam_capture #(.SCALE(SCALE), .ADDR_W(ADDR_W)) uut (
        .pclk(pclk), .arstn(arstn), .i_config_done(config_done),
        .i_pixel_byte(pbyte), .i_href(href), .i_vsync(vsync),
        .o_pixel_data(data), .o_pixel_addr(addr), .o_wr(wr)
    );

    always #(T_CLK/2) pclk = ~pclk;

    function [11:0] pix(input integer idx);
        reg [31:0] x;
        begin
            x = (idx + 1) * 32'h9E3779B1;
            pix = x[31:20];
        end
    endfunction

    integer err = 0, j = 0, r, c;
    reg chk_en = 1'b0;

    // ---------- monitor: kiem tra moi lan o_wr ----------
    always @(negedge pclk) begin
        if (arstn && wr === 1'b1) begin
            if (!chk_en) begin
                err = err + 1;
                $display("ERROR! o_wr asserted when it must be ignored (t=%0t)", $time);
            end
            else begin
                r = (j / IMG_W) * SCALE;
                c = (j % IMG_W) * SCALE;
                if (addr !== j) begin
                    err = err + 1;
                    if (err < 10) $display("ERROR! sample %0d: addr=%0d expected %0d", j, addr, j);
                end
                if (data !== pix(r*640 + c)) begin
                    err = err + 1;
                    if (err < 10) $display("ERROR! sample %0d: data=%h expected %h (row=%0d col=%0d)",
                                           j, data, pix(r*640 + c), r, c);
                end
                j = j + 1;
            end
        end
    end

    // ---------- camera gia lap ----------
    task send_row(input integer row);
        integer k;
        reg [11:0] p;
        begin
            for (k = 0; k < 1280; k = k + 1) begin
                @(negedge pclk);
                href  = 1'b1;
                p     = pix(row*640 + k/2);
                pbyte = (k % 2 == 0) ? {4'h0, p[11:8]} : p[7:0];
            end
            @(negedge pclk);
            href  = 1'b0;
            pbyte = $urandom;
            repeat (10) @(negedge pclk);     // blanking giua 2 dong
        end
    endtask

    task send_frame(input integer nrows);
        integer rr;
        begin
            @(negedge pclk) vsync = 1'b1;
            repeat (4) @(negedge pclk);
            vsync = 1'b0;                    // canh xuong = frame_start
            repeat (20) @(negedge pclk);
            for (rr = 0; rr < nrows; rr = rr + 1) send_row(rr);
            repeat (20) @(negedge pclk);
        end
    endtask

    task check_count(input [255:0] msg);
        begin
            if (j !== EXP_WR) begin
                err = err + 1;
                $display("ERROR! [%0s] %0d writes, expected %0d", msg, j, EXP_WR);
            end
        end
    endtask

    initial begin
        $dumpfile("sim/cam_capture.vcd");
        $dumpvars(0, cam_capture_tb);
    end

    initial begin: TB
        arstn = 1'b0; vsync = 1'b1; href = 1'b0; pbyte = 8'h00; config_done = 1'b0;
        repeat (3) @(negedge pclk);
        arstn = 1'b1;
        repeat (3) @(negedge pclk);

        $display("[1] config chua xong -> khong ghi");
        send_frame(NROWS);

        $display("[2] khung dau sau config bi bo qua");
        config_done = 1'b1;
        send_frame(NROWS);

        $display("[3] khung 2: thu anh, dia chi 0.. va lay mau 1/%0d", SCALE*SCALE);
        chk_en = 1'b1; j = 0;
        send_frame(NROWS);
        check_count("frame A");

        $display("[4] khung 3: dia chi phai quay ve 0");
        j = 0;
        send_frame(NROWS);
        check_count("frame B");

        $display("[5] het khung -> IDLE, ngo ra ve 0");
        chk_en = 1'b0;
        @(negedge pclk) vsync = 1'b1;
        repeat (5) @(negedge pclk);
        if (wr !== 1'b0 || data !== 12'h0 || addr !== '0) begin
            err = err + 1;
            $display("ERROR! IDLE: wr=%b data=%h addr=%0d, expected 0", wr, data, addr);
        end

        $display("[6] reset bat dong bo");
        #3 arstn = 1'b0; #1;
        if (wr !== 1'b0 || data !== 12'h0 || addr !== '0) begin
            err = err + 1;
            $display("ERROR! reset must clear outputs");
        end
        #5 arstn = 1'b1;

        if (err == 0) $display("SUCCESS!");
        else          $display("FAIL! %0d error(s)", err);
        $finish;
    end
endmodule