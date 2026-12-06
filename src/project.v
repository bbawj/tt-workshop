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

    localparam integer PIPE_WIDTH      = 11;
    localparam integer CORDIC_ITERATIONS = 6;
    localparam integer LOG_APPROX_LATENCY = 3;
    // Total cycles from dx/dy (sampled from hpos/vpos) to the final pixel
    // bit. hsync/vsync/video_active must be delayed by the same amount so
    // they stay aligned with the pixel they're framing -- otherwise the
    // displayed image is shifted relative to the sync signals, which wraps
    // into a visible seam at the start of each line (hpos near 0).
    localparam integer PIPE_LATENCY = CORDIC_ITERATIONS + LOG_APPROX_LATENCY;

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
        .WIDTH(PIPE_WIDTH),
        .ITERATIONS(CORDIC_ITERATIONS)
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
        .k_in(ui_in[1:0]),
        .c_in(ui_in[3:2]),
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

    // Delay hsync/vsync/video_active by PIPE_LATENCY cycles so they line up
    // with `pixel`, which was computed from hpos/vpos as of that many
    // cycles ago.
    reg [PIPE_LATENCY-1:0] hsync_sr, vsync_sr, video_active_sr;
    always @(posedge clk) begin
        hsync_sr        <= {hsync_sr[PIPE_LATENCY-2:0], hsync};
        vsync_sr        <= {vsync_sr[PIPE_LATENCY-2:0], vsync};
        video_active_sr <= {video_active_sr[PIPE_LATENCY-2:0], video_active};
    end
    wire hsync_d        = hsync_sr[PIPE_LATENCY-1];
    wire vsync_d        = vsync_sr[PIPE_LATENCY-1];
    wire video_active_d = video_active_sr[PIPE_LATENCY-1];

    wire R = video_active_d & pixel;
    wire G = video_active_d & pixel;
    wire B = video_active_d & pixel;

    // TinyVGA PMOD bit order: {hsync, B0, G0, R0, vsync, B1, G1, R1}
    assign uo_out  = {hsync_d, B, G, R, vsync_d, B, G, R};
    assign uio_out = 8'b0;
    assign uio_oe  = 8'b0;

    // List unused inputs to avoid unused-signal lint warnings.
    // ui_in[3:0] is used above (phase_calc's k_in/c_in weights).
    wire _unused = &{ena, ui_in[7:4], uio_in, 1'b0};

endmodule
