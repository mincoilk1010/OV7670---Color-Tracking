/*NOTE: Q8(value = real_value * 2^8)
    Q16(value = real_value * 2^16)
*/
module RGB_to_YCbCr (
    input  wire [11:0] i_rgb,
    output wire [7:0]  o_y,
    output wire [7:0]  o_cb,
    output wire [7:0]  o_cr
);
    wire signed [4:0] r = {1'b0, i_rgb[11:8]};
    wire signed [4:0] g = {1'b0, i_rgb[7:4]};
    wire signed [4:0] b = {1'b0, i_rgb[3:0]};

    wire signed [5:0]  rg = r - g;
    wire signed [5:0]  bg = b - g;

    // Y = 0.299(R-G) + 0.114(B-G) + G   (Q8)
    wire signed [15:0] y_fx  = 77*rg + 29*bg + (g <<< 8);

    // (B-Y), (R-Y) dua ve Q8 de cung thang voi y_fx
    wire signed [15:0] by_fx = (b <<< 8) - y_fx;
    wire signed [15:0] ry_fx = (r <<< 8) - y_fx;

    // Cb = 0.564(B-Y), Cr = 0.713(R-Y)   (Q16)
    wire signed [26:0] cb_fx = 144 * by_fx;
    wire signed [26:0] cr_fx = 183 * ry_fx;

    // Quy ve thang 8 bit (x16) + offset 128 cho Cb, Cr
    wire signed [26:0] cb_s = (cb_fx >>> 12) + 128;
    wire signed [26:0] cr_s = (cr_fx >>> 12) + 128;

    assign o_y  = y_fx >>> 4;
    assign o_cb = cb_s[7:0];
    assign o_cr = cr_s[7:0];
endmodule