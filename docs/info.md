## How it works

The project aim is to build a logarithmic spiral curve and output that onto a VGA interface.

The spiral is represented as: \(r = a e^{b\theta}\)  which can be simplified to 

ln r = ln a + b*theta

ln r - b *theta = ln a <-- this is a constant!

hence, if we have some arbitrary pixel at x and y, if we can convert that to a radius r and angle around the origin theta, there is a constant value we can use to determine the color of that pixel.

To convert x and y to r and theta is equivalent to applying a series of rotations on the vector <x,y> such that y becomes 0. You can imagine that the vector is transformed now to one that is completely flat. The sum of the rotations used to do that is theta and since it is flat, r = the value of x.

To approximate the ln is another series of tricks. // todo: place tricks


## How to test

- Plug a TinyVGA PMOD into the output pins and a VGA monitor into that.
- Clock the design at 25.2MHz (the standard 640x480@60Hz pixel clock) and release reset.
- You should see a spinning logarithmic-spiral "snail shell" pattern animate across the screen.
- ui[1:0] sets K (angle weight, controls arm count/tightness) and ui[3:2] sets C (log(r) weight, controls radial band spacing) - change them live to reshape the spiral.
- No hardware handy? Load the design at https://vga-playground.com/?repo=https://github.com/bbawj/tt-workshop to see it running live in the browser.
- To test the RTL directly instead of the rendered image, run the cocotb testbench in `test/` (`make` in that directory) - it drives each pipeline stage (coord_center, cordic_vectoring, log_approx, phase_calc, band_output) independently of VGA timing.

## External hardware

A TinyVGA PMOD (https://github.com/mole99/tiny-vga) on the output pins, wired to a VGA monitor.

## References

Ken Shriff's post reverse-engineering the original chip implementing production grade CORDIC: https://www.righto.com/2026/09/8087-tangent-cordic.html
