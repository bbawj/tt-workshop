`default_nettype none

// Combines angle and log-radius into the spiral phase:
//   phase = K*theta + C*log_r   (wrapping arithmetic, mod one full turn)
// Curves of constant phase are logarithmic spirals (r = A*e^(-b*theta)),
// which is what turns the (r, theta) pair into a snail-shell banding.
module phase_calc #(
    parameter integer WIDTH      = 12,
    parameter [WIDTH-1:0] FRAME_STEP = 100  // phase added per frame; controls animation speed
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       vsync,
    input  wire [1:0] k_in,  // angle weighting (arm count/tightness), runtime-adjustable
    input  wire [1:0] c_in,  // log(r) weighting (radial band spacing), runtime-adjustable
    input  wire [WIDTH-1:0] theta_in,
    input  wire [WIDTH-1:0] log_r_in,
    output wire [WIDTH-1:0] phase_out
);

  // frame_phase increments once per frame (on vsync's falling edge, i.e. the
  // start of the next frame's sync pulse) and wraps naturally since it's a
  // WIDTH-bit register. It must only change between frames, not mid-frame,
  // or every pixel in a frame would see a different offset.
  reg vsync_q;
  reg [WIDTH-1:0] frame_phase;
  always @(posedge clk) begin
    if (!rst_n) begin
      vsync_q     <= 1'b1;
      frame_phase <= '0;
    end else begin
      vsync_q <= vsync;
      if (vsync_q && !vsync) frame_phase <= frame_phase + FRAME_STEP;
    end
  end

  assign phase_out = (theta_in << k_in) + (log_r_in << c_in) + frame_phase;

endmodule
