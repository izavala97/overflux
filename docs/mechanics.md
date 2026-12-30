# Mechanics

Sunset Quay is a three-lap sprint. You start with one boost. Spend it on a straight, then aim for a mint pad to recharge. Each pad is four meters wide, holds no inventory of its own and works for both racers. Charges do not stack. A boost targets 55 m/s instead of 37 m/s for 1.15 seconds. Hitting a rail caps speed at 16 m/s and nudges the kart inward.

Steering is assisted. The kart advances along a closed curve with a lateral offset and an angle relative to the road. Holding the accelerator alone will move you around the course, but cornering well avoids rail penalties and lines up pickups. Braking slows the kart without reversing. Karts can overlap: there are no body collisions or offensive items in this prototype.

The server locks the grid for three seconds, then compares cumulative distances. If both cross in one tick, the smaller fraction of the tick needed to reach the finish wins. Exactly equal crossings favor the first slot. The race ends for both players immediately. Exit to the menu to join again.
