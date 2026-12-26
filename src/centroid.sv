`timescale 1ns/1ps

module centroid #(
    parameter IMG_W     = 320,
    parameter IMG_H     = 240,
    parameter MIN_COUNT = 200,
    parameter X_W       = $clog2(IMG_W),
    parameter Y_W       = $clog2(IMG_H),
    parameter CNT_W     = $clog2(IMG_W*IMG_H + 1),
    parameter SUM_W     = CNT_W + ((X_W > Y_W) ? X_W : Y_W)
)(
    input  wire             pclk,
    input  wire             arstn,
    input  wire             i_frame_end,
    input  wire             i_valid,
    input  wire             i_hit,            
    input  wire [X_W-1:0]   i_x,
    input  wire [Y_W-1:0]   i_y,

    output reg  [X_W-1:0]   o_cx,
    output reg  [Y_W-1:0]   o_cy,
    output reg  [X_W-1:0]   o_x_min, o_x_max,
    output reg  [Y_W-1:0]   o_y_min, o_y_max,
    output reg              o_found
);

    logic [CNT_W-1:0] cnt;
    logic [SUM_W-1:0] sum_x, sum_y;
    logic [X_W-1:0]   bx_min, bx_max;
    logic [Y_W-1:0]   by_min, by_max;

    always_ff @(posedge pclk or negedge arstn) begin
        if (!arstn || i_frame_end) begin end   
    end

    always_ff @(posedge pclk or negedge arstn) begin
        if (!arstn) begin
            cnt <= '0; sum_x <= '0; sum_y <= '0;
            bx_min <= IMG_W-1; bx_max <= '0;
            by_min <= IMG_H-1; by_max <= '0;
        end else if (i_frame_end) begin
            cnt <= '0; sum_x <= '0; sum_y <= '0;
            bx_min <= IMG_W-1; bx_max <= '0;
            by_min <= IMG_H-1; by_max <= '0;
        end else if (i_valid && i_hit) begin
            cnt   <= cnt + 1'b1;
            sum_x <= sum_x + i_x;
            sum_y <= sum_y + i_y;
            if (i_x < bx_min) bx_min <= i_x;
            if (i_x > bx_max) bx_max <= i_x;
            if (i_y < by_min) by_min <= i_y;
            if (i_y > by_max) by_max <= i_y;
        end
    end

    // ---------- 2. Chot + chia tuan tu (restoring) ----------
    typedef enum logic [1:0] {IDLE, DIV_X, DIV_Y} state_t;
    state_t state;

    logic [CNT_W-1:0]           lat_cnt;
    logic [SUM_W-1:0]           lat_sy;
    logic [SUM_W-1:0]           quo;
    logic [CNT_W:0]             rem;
    logic [$clog2(SUM_W+1)-1:0] bit_cnt;

    wire [CNT_W:0] tmp = {rem[CNT_W-1:0], quo[SUM_W-1]};
    wire           ge  = (tmp >= {1'b0, lat_cnt});

    always_ff @(posedge pclk or negedge arstn) begin
        if (!arstn) begin
            state <= IDLE; o_found <= 1'b0;
            o_cx <= '0; o_cy <= '0;
            o_x_min <= '0; o_x_max <= '0; o_y_min <= '0; o_y_max <= '0;
            lat_cnt <= '0; lat_sy <= '0; quo <= '0; rem <= '0; bit_cnt <= '0;
        end else begin
            case (state)
                IDLE: if (i_frame_end) begin
                    if (cnt >= MIN_COUNT) begin
                        o_x_min <= bx_min; o_x_max <= bx_max;
                        o_y_min <= by_min; o_y_max <= by_max;
                        lat_cnt <= cnt;
                        lat_sy  <= sum_y;
                        quo     <= sum_x;
                        rem     <= '0;
                        bit_cnt <= SUM_W;
                        state   <= DIV_X;
                    end else begin
                        o_found <= 1'b0;     // giu cx, cy, bbox cu
                    end
                end

                DIV_X: begin
                    if (bit_cnt != 0) begin
                        rem     <= ge ? (tmp - {1'b0, lat_cnt}) : tmp;
                        quo     <= {quo[SUM_W-2:0], ge};
                        bit_cnt <= bit_cnt - 1'b1;
                    end else begin
                        o_cx    <= quo[X_W-1:0];
                        quo     <= lat_sy;
                        rem     <= '0;
                        bit_cnt <= SUM_W;
                        state   <= DIV_Y;
                    end
                end

                DIV_Y: begin
                    if (bit_cnt != 0) begin
                        rem     <= ge ? (tmp - {1'b0, lat_cnt}) : tmp;
                        quo     <= {quo[SUM_W-2:0], ge};
                        bit_cnt <= bit_cnt - 1'b1;
                    end else begin
                        o_cy    <= quo[Y_W-1:0];
                        o_found <= 1'b1;
                        state   <= IDLE;
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule