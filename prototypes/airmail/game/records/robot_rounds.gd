extends RefCounted

# Stops are working positions on the public pavement, separate from customer queues.
# Speeds, starting phases and dwell times distinguish the services at squad zoom.
const RUNS=[
    ["Exchange post","Runner",1.24,1.8,[Vector2(-60,-23.1),Vector2(-43,-23.1),Vector2(-42,-26),Vector2(-56,-24.0)]],
    # Deliver along the loading apron south of the service island. The queue
    # on its north side leaves foot traffic room but cannot pass a loaded porter.
    ["Records deliveries","Porter",.96,3.5,[Vector2(3.5,-32.),Vector2(9.4,-32.),Vector2(9.4,-35.),Vector2(3.5,-35.)]],
    ["Café table service","Clerk",.93,2.6,[Vector2(-70.5,-13.3),Vector2(-65.,-17.2),Vector2(-69.1,-16.9)]],
    # Pass on the kerb side of Meridian. The strip under the canopy serves the booking windows.
    ["Quay circular","Runner",1.32,1.4,[Vector2(-61.7,-5.8),Vector2(-55,-6.8),Vector2(-44,-8.),Vector2(-44,.45),Vector2(-62,.45)]],
    ["Rocket Market freight","Porter",1.03,2.8,[Vector2(-55.5,22.),Vector2(-39,21.2),Vector2(-37,23.),Vector2(-56,23.)]],
    ["Lyric evening papers","Clerk",1.04,2.5,[Vector2(48,-27.5),Vector2(52.5,-27.),Vector2(55.5,-27.5),Vector2(56,-33.)]],
    ["Pneumatic Post collection","Runner",1.36,1.5,[Vector2(38,-5.5),Vector2(48,-6.),Vector2(55,-6.5),Vector2(56,-11.)]],
    ["Radiogram film library","Runner",1.22,2.0,[Vector2(-69,-228),Vector2(-66,-230),Vector2(-55,-225),Vector2(-59,-218),Vector2(-68,-220)]],
    ["Radiogram studio service","Clerk",.88,3.2,[Vector2(-50,-216),Vector2(-44,-218),Vector2(-46,-229),Vector2(-50,-226)]],
    ["Lido towel deliveries","Porter",.91,3.0,[Vector2(21,93),Vector2(33,93),Vector2(37,96),Vector2(21,96)]],
    ["Lido terrace service","Clerk",.98,2.4,[Vector2(41,134),Vector2(47,132),Vector2(48,120),Vector2(42,120)]],
    ["Zephyr late edition","Runner",1.30,1.6,[Vector2(-239,194),Vector2(-246,193),Vector2(-247,200),Vector2(-243,201)]],
    ["Zephyr baggage","Porter",1.04,3.1,[Vector2(-267,185),Vector2(-263,189),Vector2(-259,191),Vector2(-260,186)]],
    ["Crown post","Runner",1.23,1.9,[Vector2(-287,-181),Vector2(-279,-181),Vector2(-277,-189),Vector2(-286,-187)]]
]
