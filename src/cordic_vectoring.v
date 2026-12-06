`default_nettype none

// Vectoring-mode CORDIC: converts a Cartesian vector (dx, dy) into
// magnitude/angle form (r, theta) using only shift-add stages.
// Intended to be unrolled into ITERATIONS pipeline stages, one per
// atan(2^-i) micro-rotation, so it can accept a new (dx, dy) every clock.
module cordic_vectoring #(
    parameter integer ITERATIONS = 12,
    parameter integer WIDTH      = 12
) (
    input  wire                    clk,
    input  wire                    rst_n,
    input  wire signed [WIDTH-1:0] dx_in,
    input  wire signed [WIDTH-1:0] dy_in,
    output wire        [WIDTH-1:0] r_out,     // magnitude, scaled by the CORDIC gain (~1.6467)
    output wire        [WIDTH-1:0] theta_out  // angle, as a fraction of one full turn
);
  reg signed [WIDTH-1:0] x [0:ITERATIONS-1];
  reg signed [WIDTH-1:0] y [0:ITERATIONS-1];
  reg signed [WIDTH-1:0] z [0:ITERATIONS-1];
  reg [ITERATIONS-1:0] xsign_q;
  always @(posedge clk) begin
    if (!rst_n) begin
      xsign_q <= {ITERATIONS{1'b0}};
    end else begin
      xsign_q <= {dx_in[WIDTH-1], xsign_q[ITERATIONS-1:1]};
      x[ITERATIONS-1] <= dx_in[WIDTH-1] ? -dx_in : dx_in;
      y[ITERATIONS-1] <= dy_in;
      z[ITERATIONS-1] <= 0;
    end
  end

  // atan(2^-i) precomputed as a fraction of one full turn. The constants
  // below are scaled for a 12-bit turn (4096 == 360 deg); for other WIDTHs
  // they're rescaled by TURN_SHIFT so a full turn is always 2^WIDTH.
  // Yosys's Verilog frontend doesn't accept a localparam array initialized
  // with a SystemVerilog '{...} literal, so build the table with plain
  // per-index assigns instead.
  localparam integer TURN_SHIFT = 12 - WIDTH;
  wire [WIDTH-1:0] table_value[0:15];
  assign table_value[0]  = 512 >> TURN_SHIFT;  // atan(2^0)   = 45.000000 deg
  assign table_value[1]  = 302 >> TURN_SHIFT;  // atan(2^-1)  = 26.565051 deg
  assign table_value[2]  = 160 >> TURN_SHIFT;  // atan(2^-2)  = 14.036243 deg
  assign table_value[3]  = 81 >> TURN_SHIFT;  // atan(2^-3)  = 7.125016  deg
  assign table_value[4]  = 41 >> TURN_SHIFT;  // atan(2^-4)  = 3.576334  deg
  assign table_value[5]  = 20 >> TURN_SHIFT;  // atan(2^-5)  = 1.789911  deg
  assign table_value[6]  = 10 >> TURN_SHIFT;  // atan(2^-6)  = 0.895174  deg
  assign table_value[7]  = 5 >> TURN_SHIFT;  // atan(2^-7)  = 0.447614  deg
  assign table_value[8]  = 3 >> TURN_SHIFT;  // atan(2^-8)  = 0.223811  deg
  assign table_value[9]  = 1 >> TURN_SHIFT;  // atan(2^-9)  = 0.111906  deg
  assign table_value[10] = 1 >> TURN_SHIFT;  // atan(2^-10) = 0.055953  deg
  assign table_value[11] = 0;  // atan(2^-11) = 0.027977  deg (rounds to 0 at this WIDTH)
  assign table_value[12] = 0;  // atan(2^-12) = 0.013988  deg
  assign table_value[13] = 0;  // atan(2^-13) = 0.006994  deg
  assign table_value[14] = 0;  // atan(2^-14) = 0.003497  deg
  assign table_value[15] = 0;  // atan(2^-15) = 0.001749  deg

  genvar i;
  for (i = 0; i < ITERATIONS - 1; i = i + 1) begin
    wire [WIDTH-1:0] xshift, yshift;
    wire ynegative;
    assign yshift = y[ITERATIONS-i-1] >>> i;
    assign xshift = x[ITERATIONS-i-1] >>> i;
    assign ynegative = y[ITERATIONS-i-1][WIDTH-1] == 1'b1;
    always @(posedge clk) begin
      y[ITERATIONS-i-2] <= y[ITERATIONS-i-1] + (ynegative ? xshift : (~xshift + 1));
      x[ITERATIONS-i-2] <= x[ITERATIONS-i-1] + (ynegative ? (~yshift + 1) : yshift);
      z[ITERATIONS-i-2] <= z[ITERATIONS-i-1] + (ynegative ? (~table_value[i] + 1) : table_value[i]);
    end
  end
  // TODO: pipeline of ITERATIONS shift-add stages. Stage i:
  //   d_i = -sign(y_i) (drive y toward zero -> vectoring mode)
  //   x_{i+1} = x_i - d_i * (y_i >>> i)
  //   y_{i+1} = y_i + d_i * (x_i >>> i)
  //   z_{i+1} = z_i - d_i * atan_table[i]
  // atan_table[i] = atan(2^-i) as a precomputed fixed-point constant.
  // After the last stage: r_out = x_N, theta_out = z_N.

  assign r_out     = x[0];
  // dx on the left side (negative x side of the curve) needs a 180-theta
  // correction. Half a turn is 2^(WIDTH-1) regardless of WIDTH.
  localparam [WIDTH-1:0] HALF_TURN = 1 << (WIDTH - 1);
  assign theta_out = xsign_q[0] ? (HALF_TURN - z[0]) : z[0];

endmodule
