`default_nettype none

// Top-level: wires the VGA sync generator into the snail-shell pixel
// pipeline (coord_center -> cordic_vectoring -> log_approx -> phase_calc
// -> band_output) and drives the TinyVGA PMOD output mapping.
module tt_um_snail_shader (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);

    localparam integer PIPE_WIDTH = 12;

    wire       hsync, vsync, video_active;
    wire [9:0] hpos, vpos;

    vga_sync vga_sync_inst (
        .clk(clk),
        .rst_n(rst_n),
        .hsync(hsync),
        .vsync(vsync),
        .hpos(hpos),
        .vpos(vpos),
        .video_active(video_active)
    );

    wire signed [PIPE_WIDTH-1:0] dx, dy;

    coord_center #(
        .WIDTH(PIPE_WIDTH)
    ) coord_center_inst (
        .hpos(hpos),
        .vpos(vpos),
        .dx(dx),
        .dy(dy)
    );

    wire [PIPE_WIDTH-1:0] r, theta;

    cordic_vectoring #(
        .WIDTH(PIPE_WIDTH)
    ) cordic_vectoring_inst (
        .clk(clk),
        .rst_n(rst_n),
        .dx_in(dx),
        .dy_in(dy),
        .r_out(r),
        .theta_out(theta)
    );

    wire [PIPE_WIDTH-1:0] log_r, theta_delayed;

    log_approx #(
        .WIDTH(PIPE_WIDTH)
    ) log_approx_inst (
        .clk(clk),
        .r_in(r),
        .theta_in(theta),
        .theta_out(theta_delayed),
        .log_r_out(log_r)
    );

    wire [PIPE_WIDTH-1:0] phase;

    phase_calc #(
        .WIDTH(PIPE_WIDTH)
    ) phase_calc_inst (
        .clk(clk),
        .rst_n(rst_n),
        .vsync(vsync),
        .theta_in(theta_delayed),
        .log_r_in(log_r),
        .phase_out(phase)
    );

    wire pixel;

    band_output #(
        .WIDTH(PIPE_WIDTH)
    ) band_output_inst (
        .phase_in(phase),
        .pixel_out(pixel)
    );

    wire R = video_active & pixel;
    wire G = video_active & pixel;
    wire B = video_active & pixel;

    // TinyVGA PMOD bit order: {hsync, B0, G0, R0, vsync, B1, G1, R1}
    assign uo_out  = {hsync, B, G, R, vsync, B, G, R};
    assign uio_out = 8'b0;
    assign uio_oe  = 8'b0;

    // List unused inputs to avoid unused-signal lint warnings.
    wire _unused = &{ena, ui_in, uio_in, 1'b0};

endmodule
