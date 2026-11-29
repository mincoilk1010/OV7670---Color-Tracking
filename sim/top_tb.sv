`timescale 1ns/1ps

module top_tb();

    // ---------------- tham so ----------------
    localparam real T_CLK   = 10.0;      // 100 MHz
    localparam real T_PCLK  = 40;    // 24 MHz (camera)
    localparam LINE_CLKS    = 1568;      // 784 tP, tP = 2 PCLK
    localparam HREF_START   = 160;
    localparam HREF_LEN     = 1280;      // 640 pixel * 2 byte
    localparam EXP_WRITES   = 75;        // so giao dich SCCB mong doi
    localparam FRAMES_CHECK = 2;         // so khung VGA kiem tra

    // ---------------- DUT ----------------
    reg         clk = 1'b0;
    reg         arstn;
    reg         i_start;
    reg         pclk = 1'b0;
    reg  [7:0]  cam_d;
    reg         cam_href;
    reg         cam_vsync;
    tri1        sda;                      // keo len nhu dien tro 4.7k
    wire        scl, xclk, cam_reset, cam_pwdn;
    wire        hsync, vsync;
    wire [3:0]  red, green, blue;

    top uut (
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

    // clock 25 MHz cua VGA (lay phan cap de lay mau dung nhip)
    wire vclk = uut.top_vga.clk_25Mhz;

    // ---------------- anh mau: ham cua chi so pixel ----------------
    function automatic [11:0] pix(input integer idx);
        reg [31:0] x;
        begin
            x   = (idx + 1) * 32'h9E3779B1;
            pix = x[31:20];
        end
    endfunction

    integer err_cfg = 0, err_cam = 0, err_sync = 0, err_pix = 0, err_blank = 0;

    // =====================================================
    // 1. Mo hinh camera OV7670
    // =====================================================
    integer frame_cnt = 0;

    task automatic cam_line(input en, input integer row);
        integer k, idx;
        reg [11:0] p;
        begin
            for (k = 0; k < LINE_CLKS; k = k + 1) begin
                @(negedge pclk);                       // camera doi du lieu o canh xuong
                if (en && k >= HREF_START && k < HREF_START + HREF_LEN) begin
                    idx      = k - HREF_START;
                    p        = pix(row*640 + idx/2);
                    cam_href = 1'b1;
                    cam_d    = (idx % 2 == 0) ? {4'h0, p[11:8]} : p[7:0]; // byte1: xxxxRRRR, byte2: GGGGBBBB
                end
                else begin
                    cam_href = 1'b0;
                    cam_d    = $urandom;               // rac ngoai vung hop le
                end
            end
        end
    endtask

    initial begin: CAM
        integer r;
        cam_vsync = 1'b0; cam_href = 1'b0; cam_d = 8'h00;
        repeat (50) @(negedge pclk);
        forever begin
            cam_vsync = 1'b1;                          // xung VSYNC duong: 3 dong
            repeat (3) cam_line(1'b0, 0);
            cam_vsync = 1'b0;                          // canh xuong = bat dau khung
            frame_cnt = frame_cnt + 1;
            repeat (17) cam_line(1'b0, 0);
            for (r = 0; r < 480; r = r + 1) cam_line(1'b1, r);
            repeat (10) cam_line(1'b0, 0);
        end
    end

    // =====================================================
    // 2. Monitor SCCB: dem so START
    // =====================================================
    integer n_start = 0;
    always @(negedge sda) if (scl === 1'b1) n_start = n_start + 1;

    // =====================================================
    // 3. Monitor ghi BRAM (mien pclk)
    // =====================================================
    integer wr_cnt = 0, max_addr = 0, oob = 0, cap_frames = 0;

    always @(posedge pclk) begin
        if (arstn && uut.wr_en === 1'b1) begin
            wr_cnt = wr_cnt + 1;
            if (uut.pixel_addr > max_addr) max_addr = uut.pixel_addr;
            if (uut.pixel_addr > 307199)   oob = oob + 1;
        end
    end

    // het moi khung camera: neu co ghi thi phai du 307200 pixel
    always @(posedge cam_vsync) begin
        if (wr_cnt != 0) begin
            cap_frames = cap_frames + 1;
            if (wr_cnt != 640*480) begin
                err_cam = err_cam + 1;
                $display("ERROR! [cam] frame wrote %0d pixels, expected %0d", wr_cnt, 640*480);
            end
            wr_cnt = 0;
        end
    end

    // =====================================================
    // 4. Monitor VGA (chi dung cac chan ra)
    // =====================================================
    reg check_en = 1'b0;
    reg synced   = 1'b0;
    integer frames_checked = 0;

    reg hs_prev = 1'b1, vs_prev = 1'b1;
    reg hs_seen = 1'b0, vs_seen = 1'b0;
    integer n = 0, m = 0;
    integer hs_low = 0, hs_per = 0, vs_low = 0, vs_per = 0;
    integer px_cnt = 0, shift_hits = 0, px_err = 0;
    reg hs_rise, vs_rise, in_act;
    reg [11:0] got, expd;
    integer row, col;

    always @(posedge vclk) begin
        hs_rise = (hs_prev === 1'b0) && (hsync === 1'b1);
        vs_rise = (vs_prev === 1'b0) && (vsync === 1'b1);

        // ---- do do rong / chu ky sync ----
        hs_per = hs_per + 1;  vs_per = vs_per + 1;
        if (hsync === 1'b0) hs_low = hs_low + 1;
        if (vsync === 1'b0) vs_low = vs_low + 1;

        if (hs_rise) begin
            if (check_en && hs_seen) begin
                if (hs_low != 96)  begin err_sync = err_sync + 1; $display("ERROR! hsync low = %0d clk, expected 96", hs_low); end
                if (hs_per != 800) begin err_sync = err_sync + 1; $display("ERROR! hsync period = %0d clk, expected 800", hs_per); end
            end
            hs_seen = 1'b1; hs_low = 0; hs_per = 0;
        end
        if (vs_rise) begin
            if (check_en && vs_seen) begin
                if (vs_low != 1600)   begin err_sync = err_sync + 1; $display("ERROR! vsync low = %0d clk, expected 1600", vs_low); end
                if (vs_per != 420000) begin err_sync = err_sync + 1; $display("ERROR! vsync period = %0d clk, expected 420000", vs_per); end
            end
            vs_seen = 1'b1; vs_low = 0; vs_per = 0;
        end

        // ---- suy ra vi tri: n = so chu ky ke tu canh len hsync, m = so dong ke tu canh len vsync ----
        if (hs_rise) n = 0; else n = n + 1;
        if (vs_rise) begin
            m = 0;
            if (check_en) begin
                if (synced) frames_checked = frames_checked + 1;
                synced = 1'b1;
            end
        end
        else if (n == 48) m = m + 1;          // bat dau dong moi (sau back porch)

        // ---- kiem tra pixel ----
        if (synced) begin
            in_act = (m >= 33 && m <= 512 && n >= 48 && n <= 687);
            got    = {red, green, blue};
            if (in_act) begin
                row = m - 33;  col = n - 48;
                expd = pix(row*640 + col);
                px_cnt = px_cnt + 1;
                if (got !== expd) begin
                    px_err = px_err + 1;
                    if (got === pix(row*640 + col - 1)) shift_hits = shift_hits + 1;
                    if (px_err <= 10)
                        $display("ERROR! [pix] row=%0d col=%0d got=%h expected=%h", row, col, got, expd);
                end
            end
            else if (got !== 12'h000) begin
                err_blank = err_blank + 1;
                if (err_blank <= 5) $display("ERROR! [blank] RGB=%h, must be 0 outside active area (m=%0d n=%0d)", got, m, n);
            end
        end

        hs_prev = hsync;  vs_prev = vsync;
    end

    // =====================================================
    // Dieu khien chinh
    // =====================================================
    integer fs_at_done;
    integer xclk_edges = 0;
    always @(posedge xclk) xclk_edges = xclk_edges + 1;

    initial begin
        if ($test$plusargs("dump")) begin
            $dumpfile("sim/top.vcd");
            $dumpvars(1, top_tb);            // chi muc tren cung: giu file nho
        end
    end

    initial begin: WATCHDOG
        #600_000_000;                         // 600 ms
        $display("ERROR! Timeout (frame_cnt=%0d, n_start=%0d)", frame_cnt, n_start);
        $finish;
    end

    initial begin: MAIN
        arstn = 1'b0; i_start = 1'b0;
        repeat (20) @(posedge clk);
        arstn = 1'b1;
        repeat (10) @(posedge clk);

        // kiem tra chan dieu khien camera
        if (cam_reset !== 1'b1 || cam_pwdn !== 1'b0) begin
            err_cfg = err_cfg + 1;
            $display("ERROR! RESET must be 1 and PWDN must be 0 (got %b, %b)", cam_reset, cam_pwdn);
        end

        // bam nut start, giu cho den khi cau hinh xong (debounce co the mat vai ms)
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

        // khung 1 sau done bi bo (CONFIG_WAIT->IDLE), khung 2 duoc thu, doi them 1 khung cho chac
        wait (frame_cnt >= fs_at_done + 3);
        $display("[%0t] BRAM da co anh, bat dau kiem tra VGA", $time);
        check_en = 1'b1;

        wait (frames_checked >= FRAMES_CHECK);
        check_en = 1'b0;

        // ---- tong ket ----
        if (xclk_edges == 0) begin err_cfg = err_cfg + 1; $display("ERROR! o_xclk does not toggle"); end
        if (cap_frames == 0) begin err_cam = err_cam + 1; $display("ERROR! camera never captured a frame"); end
        if (oob != 0) begin
            err_cam = err_cam + 1;
            $display("ERROR! %0d write(s) with address > 307199 (max addr = %0d)", oob, max_addr);
        end
        if (px_err != 0) begin
            err_pix = px_err;
            if (shift_hits >= px_err*9/10)
                $display("HINT: pixel k hien thi du lieu cua pixel k-1 -> dia chi ghi dang lech +1 (xem cam_capture)");
        end

        $display("-----------------------------------------");
        $display("pixels checked : %0d", px_cnt);
        $display("cfg errors     : %0d", err_cfg);
        $display("camera errors  : %0d", err_cam);
        $display("sync errors    : %0d", err_sync);
        $display("pixel errors   : %0d", err_pix);
        $display("blank errors   : %0d", err_blank);
        if (err_cfg + err_cam + err_sync + err_pix + err_blank == 0) $display("");
        else                                                         $display("FAIL!");
        $finish;
    end

    initial begin
    #5_000_000;   // 5 ms sau khi chạy
    $display("DBG config_start=%b sccb_ready=%b state=%0d rom_addr=%0d sda=%b scl=%b",
        uut.top_cam.config_start,
        uut.top_cam.configure_cam.OV7670_config.i_sccb_ready,
        uut.top_cam.configure_cam.OV7670_config.current_state,
        uut.top_cam.configure_cam.OV7670_config.o_rom_addr,
        sda, scl);
    end 
endmodule