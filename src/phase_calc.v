`default_nettype none

// Combines angle and log-radius into the spiral phase:
//   phase = K*theta + C*log_r   (wrapping arithmetic, mod one full turn)
// Curves of constant phase are logarithmic spirals (r = A*e^(-b*theta)),
// which is what turns the (r, theta) pair into a snail-shell banding.
module phase_calc #(
    parameter integer WIDTH = 12,
    parameter integer K     = 2,   // angle weighting (arm count/tightness)
    parameter integer C     = 1    // log(r) weighting (radial band spacing)
) (
    input  wire [WIDTH-1:0] theta_in,
    input  wire [WIDTH-1:0] log_r_in,
    output wire [WIDTH-1:0] phase_out
);

  // TODO: phase_out = K*theta_in + C*log_r_in, truncated/wrapped to WIDTH
  // bits so it naturally wraps modulo one full turn.

  assign phase_out = (theta_in << K) + (log_r_in << C);

endmodule
