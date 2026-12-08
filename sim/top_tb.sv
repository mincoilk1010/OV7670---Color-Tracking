`timescale 1ns/1ps

module top_tb();

    localparam IMG_W = 320;
    localparam IMG_H = 240;
    localparam SCALE = 2;
    localparam DEPTH = IMG_W * IMG_H;

    localparam real T_CLK  = 10.0;     // 100 MHz
    localparam real T_PCLK = 40.0;     // 25 MHz (camera)
    localparam LINE_CLKS   = 1568;
    localparam HREF_START  = 160;
    localparam HREF_LEN    = 1280;
    localparam EXP_WRITES  = 75;       // giao dich SCCB
    localparam FRAMES_CHECK = 2;

    reg         clk = 1'b0, arstn, i_start;
    reg         pclk = 1'b0;
    reg  [7:0]  cam_d;
    reg         cam_href, cam_vsync;
    tri1        sda;
    wire        scl, xclk, cam_reset, cam_pwdn;
    wire        hsync, vsync;
    wire [3:0]  red, green, blue;

    top #(.IMG_W(IMG_W), .IMG_H(IMG_H), .SCALE(SCALE)) uut (
        .clk(clk), .arstn(arstn),
        .i_pclk(pclk), .i_start(i_start),
        .i_pixel_byte(cam_d), .i_href(cam_href), .i_vsync(cam_vsync),
        .io_siod(sda), .o_xclk(xclk), .o_sioc(scl),
        .o_reset(cam_reset), .o_pwdn(cam_pwdn),
        .o_hsync(hsync), .o_vsync(vsync),
        .o_red(red), .o_green(green), .o_blue(blue)
    );

    always #(T_CLK/2)  clk  = ~clk;
    always #(T_PCLK/2) pclk = ~pclk;

    wire vclk = uut.top_vga.clk_25Mhz;
    reg  check_en = 1'b0;

    function automatic [11:0] pix(input integer idx);
        reg [31:0] x;
        begin
            x = (idx + 1) * 32'h9E3779B1;
            pix = x[31:20];
        end
    endfunction

    // cam_capture giu pixel goc tren trai moi khoi SCALE x SCALE cua anh camera,
    // vga_driver lap lai pixel do SCALE x SCALE lan
    function [11:0] exp_pix(input integer row, input integer col);
        begin
            exp_pix = pix(((row/SCALE)*SCALE)*640 + (col/SCALE)*SCALE);
        end
    endfunction

    `include "/home/minh-bui/Desktop/OV7670 - Color tracking/sim/vga_monitor.svh"

    integer err_cfg = 0, err_cam = 0;

    // ================= 1. Camera OV7670 gia lap =================
    integer frame_cnt = 0;

    task automatic cam_line(input en, input integer rw);
        integer k, idx;
        reg [11:0] p;
        begin
            for (k = 0; k < LINE_CLKS; k = k + 1) begin
                @(negedge pclk);
                if (en && k >= HREF_START && k < HREF_START + HREF_LEN) begin
                    idx      = k - HREF_START;
                    p        = pix(rw*640 + idx/2);
                    cam_href = 1'b1;
                    cam_d    = (idx % 2 == 0) ? {4'h0, p[11:8]} : p[7:0];
                end
                else begin
                    cam_href = 1'b0;
                    cam_d    = $urandom;
                end
            end
        end
    endtask

    initial begin: CAM
        integer r;
        cam_vsync = 1'b0; cam_href = 1'b0; cam_d = 8'h00;
        repeat (50) @(negedge pclk);
        forever begin
            cam_vsync = 1'b1;
            repeat (3) cam_line(1'b0, 0);
            cam_vsync = 1'b0;
            frame_cnt = frame_cnt + 1;
            repeat (17) cam_line(1'b0, 0);
            for (r = 0; r < 480; r = r + 1) cam_line(1'b1, r);
            repeat (10) cam_line(1'b0, 0);
        end
    end

    // ================= 2. Monitor SCCB =================
    integer n_start = 0;
    always @(negedge sda) if (scl === 1'b1) n_start = n_start + 1;

    // ================= 3. Monitor ghi BRAM =================
    integer wr_cnt = 0, max_addr = 0, oob = 0, cap_frames = 0;
    integer exp_addr = 0, addr_err = 0;

    always @(posedge pclk) begin
        if (arstn && uut.wr_en === 1'b1) begin
            if (uut.pixel_addr !== exp_addr) addr_err = addr_err + 1;   // dia chi tuan tu 0,1,2,...
            exp_addr = exp_addr + 1;
            wr_cnt   = wr_cnt + 1;
            if (uut.pixel_addr > max_addr)   max_addr = uut.pixel_addr;
            if (uut.pixel_addr > DEPTH - 1)  oob = oob + 1;
        end
    end

    always @(posedge cam_vsync) begin
        if (wr_cnt != 0) begin
            cap_frames = cap_frames + 1;
            if (wr_cnt != DEPTH) begin
                err_cam = err_cam + 1;
                $display("ERROR! [cam] frame wrote %0d pixels, expected %0d", wr_cnt, DEPTH);
            end
            wr_cnt = 0; exp_addr = 0;
        end
    end

    // ================= Dieu khien chinh =================
    integer fs_at_done;
    integer xclk_edges = 0;
    always @(posedge xclk) xclk_edges = xclk_edges + 1;

    initial begin
        if ($test$plusargs("dump")) begin
            $dumpfile("sim/top.vcd");
            $dumpvars(1, top_tb);
        end
    end

    initial begin: WATCHDOG
        #600_000_000;
        $display("ERROR! Timeout (frame_cnt=%0d, n_start=%0d)", frame_cnt, n_start);
        $finish;
    end

    initial begin: MAIN
        arstn = 1'b0; i_start = 1'b0;
        repeat (20) @(posedge clk);
        arstn = 1'b1;
        repeat (10) @(posedge clk);

        if (cam_reset !== 1'b1 || cam_pwdn !== 1'b0) begin
            err_cfg = err_cfg + 1;
            $display("ERROR! RESET must be 1 and PWDN 0 (got %b, %b)", cam_reset, cam_pwdn);
        end

        $display("[%0t] press start", $time);
        i_start = 1'b1;
        wait (uut.top_cam.config_done === 1'b1);
        i_start = 1'b0;
        fs_at_done = frame_cnt;
        $display("[%0t] config_done, SCCB transactions = %0d", $time, n_start);
        if (n_start != EXP_WRITES) begin
            err_cfg = err_cfg + 1;
            $display("ERROR! SCCB transactions = %0d, expected %0d", n_start, EXP_WRITES);
        end

        wait (frame_cnt >= fs_at_done + 3);
        $display("[%0t] BRAM da co anh, kiem tra VGA", $time);
        check_en = 1'b1;
        wait (frames_checked >= FRAMES_CHECK);
        check_en = 1'b0;

        if (xclk_edges == 0) begin err_cfg = err_cfg + 1; $display("ERROR! o_xclk does not toggle"); end
        if (cap_frames == 0) begin err_cam = err_cam + 1; $display("ERROR! camera never captured a frame"); end
        if (oob != 0) begin
            err_cam = err_cam + 1;
            $display("ERROR! %0d write(s) with address > %0d (max addr = %0d)", oob, DEPTH-1, max_addr);
        end
        if (addr_err != 0) begin
            err_cam = err_cam + 1;
            $display("ERROR! %0d write(s) with non-sequential address", addr_err);
        end

        $display("-----------------------------------------");
        $display("pixels checked : %0d", px_cnt);
        $display("cfg errors     : %0d", err_cfg);
        $display("camera errors  : %0d", err_cam);
        $display("sync errors    : %0d", err_sync);
        $display("pixel errors   : %0d", err_pix);
        $display("blank errors   : %0d", err_blank);
        if (err_cfg + err_cam + err_sync + err_pix + err_blank == 0) $display("SUCCESS!");
        else                                                         $display("FAIL!");
        $finish;
    end
endmodule