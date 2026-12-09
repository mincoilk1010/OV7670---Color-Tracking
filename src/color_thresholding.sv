module color_thresholding (
    input  wire [7:0] i_y, i_cb, i_cr,
    input  wire [7:0] i_y_min,  i_y_max,
    input  wire [7:0] i_cb_min, i_cb_max,
    input  wire [7:0] i_cr_min, i_cr_max,
    output wire       o_hit
);
    assign o_hit = (i_y  >= i_y_min)  && (i_y  < i_y_max)  &&
                   (i_cb >= i_cb_min) && (i_cb < i_cb_max) &&
                   (i_cr >= i_cr_min) && (i_cr < i_cr_max);
endmodule