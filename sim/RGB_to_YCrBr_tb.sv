`timescale 1ns/1ps
module RGB_to_YCbCr_tb ();

logic [11:0] i_rgb = 12'd0;
wire [7:0] o_y_tb, o_cb_tb, o_cr_tb;

RGB_to_YCbCr DUT (
    .i_rgb(i_rgb),
    .o_y(o_y_tb),
    .o_cb(o_cb_tb),
    .o_cr(o_cr_tb)
);

    int err_count = 0;

    function automatic int absdiff(input int a, input int b);
        return (a > b) ? (a - b) : (b - a);
    endfunction

    // Dat input, doi mach to hop on dinh, so voi gia tri ky vong
    task automatic check(
        input logic [11:0] rgb,
        input int exp_y, exp_cb, exp_cr,
        input int tol,
        input string name
    );
        begin
            i_rgb = rgb;
            #1;   // mach to hop: cho 1 ns de output on dinh
            if (absdiff(int'(o_y_tb),  exp_y)  > tol ||
                absdiff(int'(o_cb_tb), exp_cb) > tol ||
                absdiff(int'(o_cr_tb), exp_cr) > tol) begin
                err_count++;
                $display("ERROR [%s] rgb=%h | Y=%0d (exp %0d) Cb=%0d (exp %0d) Cr=%0d (exp %0d)",
                         name, rgb, o_y_tb, exp_y, o_cb_tb, exp_cb, o_cr_tb, exp_cr);
            end
        end
    endtask

    // Tham chieu so thuc theo Eq. 7.48, thang x16, offset 128 cho Cb/Cr
    int  r, g, b;
    real y_r, cb_r, cr_r;
    int  ref_y, ref_cb, ref_cr;

    initial begin
        // ---------- Phan 1: gia tri tinh tay (sai so 0) ----------
        //            rgb     Y   Cb   Cr
        check(12'h000,   0, 128, 128, 0, "den");
        check(12'hF00,  72,  87, 247, 0, "do thuan");
        check(12'h00F,  27, 247, 108, 0, "xanh duong thuan");
        check(12'h888, 128, 128, 128, 0, "xam");

        // ---------- Phan 2: quet 4096 to hop, so voi so thuc ----------
        for (int i = 0; i < 4096; i++) begin
            r = i[11:8];
            g = i[7:4];
            b = i[3:0];

            y_r  = 0.299*r + 0.587*g + 0.114*b;
            cb_r = 0.564 * (b - y_r);
            cr_r = 0.713 * (r - y_r);

            ref_y  = $rtoi(y_r * 16.0 + 0.5);
            ref_cb = $rtoi(cb_r * 16.0 + 128.0 + 0.5);
            ref_cr = $rtoi(cr_r * 16.0 + 128.0 + 0.5);

            check(i[11:0], ref_y, ref_cb, ref_cr, 3, "sweep");
        end

        if (err_count == 0) $display("SUCCESS!");
        else                $display("FAIL! %0d loi.", err_count);
        $finish;
    end

endmodule
