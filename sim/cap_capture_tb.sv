`timescale 1ns / 1ps

module cam_capture_tb();

    localparam real T_CLK = 41.67;
    localparam nRows = 480,
               nCols = 640;

    // DUT signals
    reg         pclk = 1'b0;
    reg         arstn;
    reg         i_config_done;
    reg  [7:0]  i_pixel_byte;
    reg         i_href;
    reg         i_vsync;
    wire [11:0] o_pixel_data;
    wire [18:0] o_pixel_addr;
    wire        o_wr;

    cam_capture uut (
        .pclk         (pclk),
        .arstn        (arstn),
        .i_config_done(i_config_done),
        .i_pixel_byte (i_pixel_byte),
        .i_href       (i_href),
        .i_vsync      (i_vsync),
        .o_pixel_data (o_pixel_data),
        .o_pixel_addr (o_pixel_addr),
        .o_wr         (o_wr)
    );

    integer err_count = 0;
    integer i, j;

    // 2 dong du lieu: byte chan = xxxx RRRR, byte le = GGGG BBBB
    reg [7:0] ROM [0:(4*nCols)-1];

    reg [18:0] hold_addr;
    reg [11:0] hold_data;

    // 24 MHz pixel clock
    always #(T_CLK/2) pclk = ~pclk;

    // VSYNC duong: len 1 (vung dong bo) roi xuong 0 = bat dau khung
    task FrameStart();
        begin
            @(negedge pclk) i_vsync = 1;
            @(negedge pclk) i_vsync = 1;
            @(negedge pclk) i_vsync = 0;      // canh xuong = frame_start
            repeat (3) @(negedge pclk);
        end
    endtask

    // canh len cua vsync = ket thuc khung
    task FrameEnd();
        begin
            @(negedge pclk) i_vsync = 1;
            repeat (3) @(negedge pclk);
        end
    endtask

    // moi ngo ra phai bang 0
    task CheckOutputsZero(input [255:0] msg);
        begin
            if (o_wr !== 1'b0 || o_pixel_data !== 12'h0 || o_pixel_addr !== 19'h0) begin
                err_count = err_count + 1;
                $display("ERROR! [%0s] outputs must be 0: wr=%b data=%h addr=%0d",
                         msg, o_wr, o_pixel_data, o_pixel_addr);
            end
        end
    endtask

    // day 1 dong (2*nCols byte) voi HREF=en, kiem tra khi en=1
    // row_idx: 0 hoac 1 (chi so dong trong ROM va dia chi co so)
    task SendRow(input en, input integer row_idx, input integer addr_base);
        integer k;
        begin
            @(negedge pclk) i_href = en;
            for (k = 0; k < 2*nCols; k = k + 1) begin
                i_pixel_byte = ROM[row_idx*2*nCols + k];
                @(posedge pclk); #1;
                if (en) begin
                    if (k % 2 == 0) begin
                        // byte dau: chua co pixel moi
                        if (o_wr !== 1'b0) begin
                            err_count = err_count + 1;
                            $display("ERROR! o_wr must be 0 on first byte (k=%0d)", k);
                        end
                    end
                    else begin
                        if (o_wr !== 1'b1) begin
                            err_count = err_count + 1;
                            $display("ERROR! o_wr must be 1 after second byte (k=%0d)", k);
                        end
                        if (o_pixel_data !== {ROM[row_idx*2*nCols + k-1][3:0],
                                              ROM[row_idx*2*nCols + k]}) begin
                            err_count = err_count + 1;
                            $display("ERROR! o_pixel_data=%h wrong (k=%0d)", o_pixel_data, k);
                        end
                        if (o_pixel_addr !== addr_base + (k/2) + 1) begin
                            err_count = err_count + 1;
                            $display("ERROR! o_pixel_addr=%0d expected %0d (k=%0d)",
                                     o_pixel_addr, addr_base + (k/2) + 1, k);
                        end
                    end
                end
                else begin
                    if (o_wr !== 1'b0) begin
                        err_count = err_count + 1;
                        $display("ERROR! o_wr must stay 0 when href=0");
                    end
                end
            end
        end
    endtask

    initial begin
        $dumpfile("cam_capture.vcd");
        $dumpvars(0, cam_capture_tb);
    end

    initial begin: TB
        // du lieu gia lap
        for (i = 0; i < 4*nCols; i = i + 1) begin
            if (i % 2 == 0) ROM[i] = {4'h0, 4'($urandom % 16)};
            else            ROM[i] = $urandom % 256;
        end

        // khoi tao
        arstn = 1'b0; i_vsync = 1'b1; i_href = 1'b0;
        i_pixel_byte = 8'h00; i_config_done = 1'b0;
        repeat (3) @(negedge pclk);
        arstn = 1'b1;
        repeat (3) @(negedge pclk);

        // 1. i_config_done = 0: bo qua moi thu
        $display("[1] config not done -> outputs stay 0");
        FrameStart(); FrameEnd();
        CheckOutputsZero("config not done");

        // 2. config_done = 1, frame_start dau tien (CONFIG_WAIT -> IDLE),
        //    khung nay bi bo qua du co href
        $display("[2] first frame after config is ignored");
        @(negedge pclk) i_config_done = 1'b1;
        FrameStart();
        for (j = 0; j < 3; j = j + 1) SendRow(1'b0, 0, 0);
        CheckOutputsZero("first frame");
        FrameEnd();

        // 3. khung thu hai (IDLE -> CAPTURE), href=0 thi bo qua
        $display("[3] second frame, href=0 -> ignored");
        FrameStart();
        SendRow(1'b0, 0, 0);
        CheckOutputsZero("href low");

        // 4. href=1: thu dong 1 (pixel k <-> addr k+1 theo thiet ke hien tai)
        $display("[4] row 0 captured");
        SendRow(1'b1, 0, 0);

        // 5. href=0 5 chu ky: dia chi va du lieu giu nguyen
        $display("[5] blanking: outputs hold");
        hold_addr = o_pixel_addr; hold_data = o_pixel_data;
        @(negedge pclk) i_href = 1'b0;
        for (i = 0; i < 5; i = i + 1) begin
            i_pixel_byte = ROM[i];
            @(posedge pclk); #1;
            if (o_pixel_addr !== hold_addr || o_pixel_data !== hold_data || o_wr !== 1'b0) begin
                err_count = err_count + 1;
                $display("ERROR! outputs must hold during blanking");
            end
        end

        // 6. dong 2: dia chi tiep tuc tu nCols (khong ve 0 giua cac dong)
        $display("[6] row 1 captured, address continues");
        SendRow(1'b1, 1, nCols);

        // 7. het khung -> IDLE: dia chi ve 0
        $display("[7] frame end -> address resets");
        FrameEnd();
        repeat (3) @(posedge pclk); #1;
        CheckOutputsZero("after frame end");

        // 8. reset giua chung
        $display("[8] async reset");
        #3 arstn = 1'b0; #1;
        if (o_wr !== 1'b0 || o_pixel_addr !== 19'h0 || o_pixel_data !== 12'h0) begin
            err_count = err_count + 1;
            $display("ERROR! reset must clear outputs");
        end
        #5 arstn = 1'b1;

        if (err_count == 0) $display("SUCCESS!");
        else                $display("FAIL! %0d error(s)", err_count);
        $finish;
    end
endmodule