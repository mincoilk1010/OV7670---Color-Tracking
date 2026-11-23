`timescale 1ns / 1ps

/*
 * Self-checking testbench for cam_init:
 *  - checks ov7670_rom content == rom.txt
 *  - bus idle before start
 *  - decodes SCCB bus (3-phase write) and compares with ROM
 *  - checks o_config_done
 */

module cam_init_tb();

    localparam T_CLK            = 10;          // 100 MHz
    localparam CLK_IN_KHZ       = 100_000;
    localparam SCL_CLK_FREQ_KHZ = 200;
    localparam MAX_ROM          = 256;
    localparam [7:0] CAM_ID_W   = 8'h42;       // {7'h21, write bit = 0}

    // DUT signals
    reg  clk = 1'b0;
    reg  arstn = 1'b1;
    reg  config_start = 1'b0;
    wire scl;
    wire config_done;
    tri1 sda;                                  // tri1 = pull-up 

    cam_init
    #(  .CLK_IN_KHZ(CLK_IN_KHZ),
        .SCL_CLK_FREQ_KHZ(SCL_CLK_FREQ_KHZ) )
    uut
    (   .clk(clk),
        .arstn(arstn),
        .i_config_start(config_start),
        .o_scl(scl),
        .o_config_done(config_done),
        .io_sda(sda)
    );

    // ROM tham chieu de doi chieu voi ov7670_rom
    reg  [7:0]  rom_addr;
    wire [15:0] rom_dout;

    ov7670_rom ROM_TB
    (   .clk(clk),
        .arstn(arstn),
        .i_addr(rom_addr),
        .o_dout(rom_dout)
    );

    reg [15:0] ROM [0:MAX_ROM-1];           

    // Du lieu mong doi (da bo FFF0, dung o FFFF)
    reg [7:0] exp_addr [0:MAX_ROM-1];
    reg [7:0] exp_data [0:MAX_ROM-1];
    integer   n_exp = 0;

    // Du lieu bat duoc tren bus
    reg [7:0] cap_id   [0:MAX_ROM-1];
    reg [7:0] cap_addr [0:MAX_ROM-1];
    reg [7:0] cap_data [0:MAX_ROM-1];
    integer   n_cap = 0;

    integer err_count = 0;

    // 100 MHz clock
    always #(T_CLK/2) clk = ~clk;

    //------------------------------------------------------------
    // SCCB bus monitor
    //------------------------------------------------------------
    reg     in_txn = 1'b0;
    integer bit_cnt = 0;
    integer phase   = 0;
    reg [7:0] shift = 8'h00;

    // START: SDA falling while SCL high
    always @(negedge sda) begin
        if (scl === 1'b1) begin
            in_txn  = 1'b1;
            bit_cnt = 0;
            phase   = 0;
        end
    end

    // STOP: SDA rising while SCL high
    always @(posedge sda) begin
        if (scl === 1'b1) in_txn = 1'b0;
    end

    // Sample SDA at rising edge of SCL
    always @(posedge scl) begin
        if (in_txn && phase < 3) begin
            if (bit_cnt < 8) begin
                shift   = {shift[6:0], (sda === 1'b1)};
                bit_cnt = bit_cnt + 1;
            end
            else begin                          // bit thu 9 = don't-care
                case (phase)
                    0: cap_id[n_cap]   = shift;
                    1: cap_addr[n_cap] = shift;
                    2: begin
                        cap_data[n_cap] = shift;
                        n_cap = n_cap + 1;
                    end
                endcase
                phase   = phase + 1;
                bit_cnt = 0;
            end
        end
    end

    //------------------------------------------------------------
    // Main test
    //------------------------------------------------------------
    integer i;
    reg     done_seen;

    initial begin
    $dumpfile("cam_init.vcd");   // thư mục sim/ phải tồn tại
    $dumpvars(0, cam_init_tb);       // 0 = lưu toàn bộ tín hiệu mọi cấp phân cấp
    end

    initial begin: TB
        $timeformat(-6, 1, " us", 10);

        // 1. nap rom.txt, mac dinh FFFF de luon co marker ket thuc
        for (i = 0; i < MAX_ROM; i = i + 1) ROM[i] = 16'hFFFF;
        $readmemh("sim/rom.txt", ROM);

        // 2. reset
        #(T_CLK*2) arstn = 1'b0;
        #(T_CLK*4) arstn = 1'b1;
        repeat (4) @(posedge clk);

        // 3. so sanh ov7670_rom voi rom.txt
        $display("[%t] Check ROM content", $time);
        for (i = 0; i < MAX_ROM; i = i + 1) begin
            @(negedge clk) rom_addr = i;
            repeat (2) @(posedge clk);           // ROM dong bo: tre 1 clk
            #1;
            if (rom_dout !== ROM[i]) begin
                $display("ERROR! ROM[%0d] = 0x%h, but rom.txt = 0x%h", i, rom_dout, ROM[i]);
                err_count = err_count + 1;
            end
            if (ROM[i] == 16'hFFFF) i = MAX_ROM;  // gap marker thi dung
        end

        // 4. tao danh sach mong doi
        for (i = 0; i < MAX_ROM; i = i + 1) begin
            if (ROM[i] == 16'hFFFF) i = MAX_ROM;
            else if (ROM[i] != 16'hFFF0) begin
                exp_addr[n_exp] = ROM[i][15:8];
                exp_data[n_exp] = ROM[i][7:0];
                n_exp = n_exp + 1;
            end
        end
        $display("Expect %0d SCCB write transactions", n_exp);

        // 5. bus phai idle truoc khi start
        repeat (10) @(posedge clk);
        if (config_done !== 1'b0) begin
            $display("ERROR! o_config_done must be 0 before start");
            err_count = err_count + 1;
        end
        if (scl === 1'b0 || sda === 1'b0) begin
            $display("ERROR! Bus must be idle (high / released) before start");
            err_count = err_count + 1;
        end
        else $display("Bus is IDLE.");

        // 6. start cau hinh
        @(posedge clk) #1 config_start = 1'b1;
        $display("[%t] Start camera config", $time);

        // 7. cho config_done (timeout 200 ms)
        done_seen = 1'b0;
        fork
            begin
                @(posedge config_done);
                done_seen = 1'b1;
            end
            begin
                #200_000_000;
            end
        join_any
        disable fork;

        if (!done_seen) begin
            $display("ERROR! Timeout: o_config_done never asserted (captured %0d/%0d)", n_cap, n_exp);
            err_count = err_count + 1;
        end
        else begin
            $display("[%t] o_config_done asserted", $time);
            #50_000;                              // cho transaction cuoi ket thuc
        end

        // 8. so sanh du lieu bat tren bus
        if (n_cap != n_exp) begin
            $display("ERROR! Captured %0d transactions, expected %0d", n_cap, n_exp);
            err_count = err_count + 1;
        end
        for (i = 0; i < n_exp && i < n_cap; i = i + 1) begin
            if (cap_id[i] !== CAM_ID_W) begin
                $display("ERROR! #%0d slave ID = 0x%h, expected 0x%h", i, cap_id[i], CAM_ID_W);
                err_count = err_count + 1;
            end
            if (cap_addr[i] !== exp_addr[i]) begin
                $display("ERROR! #%0d reg addr = 0x%h, expected 0x%h", i, cap_addr[i], exp_addr[i]);
                err_count = err_count + 1;
            end
            if (cap_data[i] !== exp_data[i]) begin
                $display("ERROR! #%0d reg data = 0x%h, expected 0x%h", i, cap_data[i], exp_data[i]);
                err_count = err_count + 1;
            end
        end

        if (err_count == 0) $display("SUCCESS!");
        else                $display("FAIL! %0d error(s)", err_count);
        $finish;
    end

endmodule