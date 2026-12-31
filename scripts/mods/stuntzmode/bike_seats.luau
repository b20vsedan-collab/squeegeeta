-- Where a bike's seats and tank really are, in metres in the bike's own space.
-- The game's seat bones do not say: against the cushion they are 7 cm high on one
-- bike and 4 cm low on another. Numbers come from the model itself, by
-- scripts/car-tools/prep/seat-shape.py; a bike that is not here gets M.shape's
-- estimate from its rider and seat bones.
-- rear: the rear seat bone's y and z, which is how a bike is recognised.
-- step: front edge of the back seat. seat: the rider's cushion just before it.
-- peg: the middle of the rider's peg, y and z; without it M.hook goes by his boot.
-- pad: the back seat where the boots go. tank: y and z of its top.
return {
    {bike="double",rear={-.7201,.4837},
        ["own.cbr600rr"]={step=-.525,seat=.352,pad=.509,tank={.10,.481}}},
    {bike="carbonrs",rear={-.5666,.4995},
        stock={peg={-.279,-.147},step=-.422,seat=.288,pad=.424},
        ["own.zx6r"]={step=-.575,seat=.325,pad=.481,tank={.08,.447}},
        ["own.zx636"]={peg={-.254,-.136},step=-.513,seat=.318,pad=.463,tank={.03,.463}}},
    {bike="sfb1000",rear={-.7162,.4784},
        stock={peg={-.334,-.109},step=-.563,seat=.324,pad=.473,tank={.03,.441}},
        ["own.fireblade"]={peg={-.260,-.127},step=-.488,seat=.295,pad=.434,tank={.03,.403}}},
    {bike="alvinov1",rear={-.5878,.5790},
        stock={peg={-.310,-.123},step=-.488,seat=.326,pad=.495,tank={.10,.458}},
        ["own.rsv4"]={peg={-.275,-.107},step=-.538,seat=.365,pad=.479,tank={.00,.474}}},
}
