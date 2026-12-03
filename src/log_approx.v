`default_nettype none

// Cheap approximation of ln(r) (or log2(r)) via the position of the
// highest set bit (priority encoder), optionally refined with the next
// couple of bits for a linear interpolation between octaves.
module log_approx #(
    parameter integer WIDTH = 12
) (
    input clk,
    input wire [WIDTH-1:0] theta_in,
    input wire [WIDTH-1:0] r_in,
    // output wire valid_o,
    output reg [WIDTH-1:0] theta_out,
    output wire [WIDTH-1:0] log_r_out
);

  // priority-encode the MSB position of r_in to get floor(log2(r)),
  // then use the following 1-2 bits below that position to interpolate
  // within the octave for a smoother gradient.

  localparam [WIDTH-1:0] FRAC_BITS = 8;

  reg [WIDTH-1:0] pos_temp;
  reg [WIDTH-1:0] pos, rem;
  reg [WIDTH-1:0] frac_norm;
  always_comb begin
    pos_temp = '0;
    pos = '0;
    rem = '0;
    for (integer i = 1; i < WIDTH; i = i + 1) begin
      if (r_in[i] == 1'b1) begin
        pos_temp = i[WIDTH-1:0];
        rem = r_in & ((1 << i) - 1);
        pos = pos_temp;
      end
    end
    // rem holds the raw bits below the MSB, whose scale depends on pos
    // (0..2^pos-1). Normalize it into an 8-bit fraction of the current
    // octave (f = rem / 2^pos, scaled to FRAC_BITS bits) so it means the
    // same thing regardless of which octave r_in falls in.
    frac_norm = (pos >= FRAC_BITS) ? (rem >> (pos - FRAC_BITS)) : (rem << (FRAC_BITS - pos));
  end

  reg [WIDTH-1:0] theta_q0, theta_q1;
  always @(posedge clk) begin
    theta_q0  <= theta_in;
    theta_q1  <= theta_q0;
    theta_out <= theta_q1;
  end

  reg [WIDTH-1:0] log2x_q0, log2x_q1;
  reg [WIDTH-1:0] lnapprox_q0, lnapprox_q1;
  always @(posedge clk) begin
    // log2(r) scaled by 2^FRAC_BITS: integer part (pos) in the high bits,
    // fractional part approximated by frac_norm + frac_norm/4
    // (log_2(1+f) approx f + f/4 for f in [0,1)).
    log2x_q0 <= (pos << FRAC_BITS) + frac_norm + (frac_norm >> 2);
    // pipeline
    log2x_q1 <= log2x_q0;
    // ln(x) = ln(2) * log_2(x); ln(2) approx 1/2 + 1/8 + 1/16, refined by an
    // extra 1/256 term (+log2x_q1>>8) to get closer to the true ln(2).
    // No final >>8: log_r_out is left as a Q8 fixed-point value (ln(r)*256),
    // keeping the fractional precision instead of truncating it away.
    lnapprox_q0 <= (log2x_q0 >> 1) + (log2x_q0 >> 3) + (log2x_q0 >> 4);
    lnapprox_q1 <= lnapprox_q0 + (log2x_q1 >> 8);
  end


  assign log_r_out = lnapprox_q1;

endmodule
