// Yeu cau testbench cha co: vclk, hsync, vsync, red, green, blue, check_en,
// va function exp_pix(row, col)
integer err_sync = 0, err_pix = 0, err_blank = 0;
integer px_cnt = 0, frames_checked = 0;
reg synced = 1'b0;
reg hs_prev = 1'b1, vs_prev = 1'b1, hs_seen = 1'b0, vs_seen = 1'b0;
integer n = 0, m = 0;
integer hs_low = 0, hs_per = 0, vs_low = 0, vs_per = 0;
reg hs_rise, vs_rise, in_act;
reg [11:0] got, expd;
integer row, col;

always @(posedge vclk) begin
    hs_rise = (hs_prev === 1'b0) && (hsync === 1'b1);
    vs_rise = (vs_prev === 1'b0) && (vsync === 1'b1);

    hs_per = hs_per + 1;  vs_per = vs_per + 1;
    if (hsync === 1'b0) hs_low = hs_low + 1;
    if (vsync === 1'b0) vs_low = vs_low + 1;

    if (hs_rise) begin
        if (check_en && hs_seen) begin
            if (hs_low != 96)  begin err_sync = err_sync + 1; $display("ERROR! hsync low = %0d, expected 96", hs_low); end
            if (hs_per != 800) begin err_sync = err_sync + 1; $display("ERROR! hsync period = %0d, expected 800", hs_per); end
        end
        hs_seen = 1'b1; hs_low = 0; hs_per = 0;
    end
    if (vs_rise) begin
        if (check_en && vs_seen) begin
            if (vs_low != 1600)   begin err_sync = err_sync + 1; $display("ERROR! vsync low = %0d, expected 1600", vs_low); end
            if (vs_per != 420000) begin err_sync = err_sync + 1; $display("ERROR! vsync period = %0d, expected 420000", vs_per); end
        end
        vs_seen = 1'b1; vs_low = 0; vs_per = 0;
    end

    // n: chu ky ke tu canh len hsync, m: so dong ke tu canh len vsync
    if (hs_rise) n = 0; else n = n + 1;
    if (vs_rise) begin
        m = 0;
        if (check_en) begin
            if (synced) frames_checked = frames_checked + 1;
            synced = 1'b1;
        end
    end
    else if (n == 48) m = m + 1;

    if (synced) begin
        in_act = (m >= 33 && m <= 512 && n >= 48 && n <= 687);
        got    = {red, green, blue};
        if (in_act) begin
            row = m - 33;  col = n - 48;
            expd = exp_pix(row, col);
            px_cnt = px_cnt + 1;
            if (got !== expd) begin
                err_pix = err_pix + 1;
                if (err_pix <= 10)
                    $display("ERROR! [pix] row=%0d col=%0d got=%h expected=%h", row, col, got, expd);
            end
        end
        else if (got !== 12'h000) begin
            err_blank = err_blank + 1;
            if (err_blank <= 5) $display("ERROR! [blank] RGB=%h outside active area (m=%0d n=%0d)", got, m, n);
        end
    end
    hs_prev = hsync;  vs_prev = vsync;
end