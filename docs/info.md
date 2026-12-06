## How it works

The project aim is to build a logarithmic spiral curve and output that onto a VGA interface.

The spiral is represented as: \(r = a e^{b\theta}\)  which can be simplified to 

ln r = ln a + b*theta

ln r - b *theta = ln a <-- this is a constant!

hence, if we have some arbitrary pixel at x and y, if we can convert that to a radius r and angle around the origin theta, there is a constant value we can use to determine the color of that pixel.

To convert x and y to r and theta is equivalent to applying a series of rotations on the vector <x,y> such that y becomes 0. You can imagine that the vector is transformed now to one that is completely flat. The sum of the rotations used to do that is theta and since it is flat, r = the value of x.

To approximate the ln is another series of tricks. // todo: place tricks


## How to test

Explain how to use your project

## External hardware

List external hardware used in your project (e.g. PMOD, LED display, etc), if any

## References

Ken Shriff's post reverse-engineering the original chip implementing production grade CORDIC: https://www.righto.com/2026/09/8087-tangent-cordic.html
