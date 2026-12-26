//frame buffer
`timescale 1ns/1ps
module cam_capture  
#(
    //for 320x240
    parameter SCALE = 2,
    parameter ADDR_W = 17
)
(
    input wire pclk,
    input wire arstn,
    input wire i_config_done,
    input wire [7:0] i_pixel_byte,
    input wire i_href,
    input wire i_vsync, //default setting: vsync is sent with negedge of pclk
    output logic [11:0] o_pixel_data, //12 bit RGB444: {RRRR, GGGG, BBBB}
    output logic [ADDR_W-1:0] o_pixel_addr, 
    output logic o_wr
);

typedef enum logic [1:0] {
    CONFIG_WAIT,
    IDLE,
    CAPTURE
} state_t;

state_t current_state, next_state;

//for detecting frame start || end
wire frame_start, frame_end;
logic prev_vsync, current_vsync;

logic r_half_data; //flag choose MSB or LSB -> 1 = [11:6] , 0 = [5:0]  
logic [3:0] pixel_data;

logic href_d; //store prev i_href
logic first_pixel; //first sampled pixel of frame keeps address 0
logic [$clog2(SCALE+1)-1:0] col_sub, row_sub; //position inside SCALE x SCALE block

//trog 1 row -> cu 2 pixel thi chi sample 1 pixel -> downscale tu 640x480 xuong 320x240
wire sample_en = (col_sub == 0) && (row_sub == 0);

always @(posedge pclk or negedge arstn) begin
    if(!arstn) begin
        prev_vsync <= 1'b0;
        current_vsync <= 1'b0;
    end
    else begin
        prev_vsync <= current_vsync;
        current_vsync <= i_vsync;
    end
end

assign frame_start = (prev_vsync) && (~current_vsync);
assign frame_end = (~prev_vsync) && (current_vsync);

//state register
always_ff @(posedge pclk or negedge arstn) begin
    if(!arstn) begin
        current_state <= CONFIG_WAIT;
    end
    else begin
        current_state <= next_state;
    end
end

//next state logic
always_comb begin 
    next_state = current_state;
    case(current_state)
        CONFIG_WAIT: begin
            if(i_config_done && frame_start) begin
                next_state = IDLE;
            end
        end
        IDLE: begin
            if(frame_start) begin
                next_state = CAPTURE;
            end
        end
        CAPTURE: begin
            if(frame_end) begin
                next_state = IDLE;
            end
        end
        default: begin
            next_state = CONFIG_WAIT;
        end
    endcase
end

//output logic
always_ff @(posedge pclk or negedge arstn) begin
    if(!arstn) begin
        o_pixel_data <= 0;
        o_pixel_addr <= 0;
        r_half_data <= 1'b0;
        pixel_data <= 4'b0;
        o_wr <= 1'b0;
        href_d <= 1'b0;
        first_pixel <= 1'b1;
        col_sub <= 0;
        row_sub <= 0;
    end
    else begin
        o_wr <= 1'b0;
        href_d <= i_href;
        case(current_state)
            CONFIG_WAIT, IDLE: begin
                o_pixel_data <= 0;
                o_pixel_addr <= 0;
                r_half_data <= 1'b0;
                first_pixel <= 1'b1;
                col_sub <= 0;
                row_sub <= 0;
            end
            CAPTURE: begin
                if(i_href) begin
                    r_half_data <= ~r_half_data;
                    if(~r_half_data) begin
                        pixel_data <= i_pixel_byte[3:0];
                    end
                    else begin
                        col_sub <= (col_sub == SCALE-1) ? 0 : col_sub + 1'b1;
                        if(sample_en) begin
                            if(first_pixel) begin
                                first_pixel <= 1'b0;
                            end
                            else begin
                                o_pixel_addr <= o_pixel_addr + 1'b1;
                            end
                            o_pixel_data <= {pixel_data, i_pixel_byte};   // {RRRR, GGGGBBBB}
                            o_wr <= 1'b1;
                        end
                    end
                end
                else begin
                    r_half_data <= 1'b0;
                    col_sub <= 0;
                    //falling edge of href = one camera line finished
                    if(href_d) row_sub <= (row_sub == SCALE-1) ? 0 : row_sub + 1'b1;
                end
            end
            default: begin
                o_pixel_data <= 0;
                o_pixel_addr <= 0;
                r_half_data <= 1'b0;
                first_pixel <= 1'b1;
            end
        endcase
    end
end
endmodule