"""Developed cloth coordinates: angle from the front, height up from the free edge."""
import math


def bell(x,ops=math):
    return ops.exp(-x*x)


def pinch(x,ops):
    return .72*bell((x-1.2)/1.1,ops) - bell(x/.79,ops)


def robe(a,v,ops=math):
    # The gathered knot is offset towards the scull. Let its narrow pleats
    # diverge and run out at different heights instead of corrugating the hem.
    down = 1-v
    side = -.28+.055*ops.sin(4*v)
    fan = 0
    for offset,spread,reach,depth in [(-.39,-.41,.43,13),(-.18,-.29,.68,15),
                                       (0,-.02,1.48,16),(.26,.33,.93,17),
                                       (.41,.58,.55,16),(.75,.54,.71,13),
                                       (1.12,.32,.46,11)]:
        mid = side+offset+spread*down+.04*ops.sin(8*v+offset*5)
        fan += depth*pinch((a-mid)/(.081+.072*down),ops)*bell(down/reach,ops)
    fan += 11*pinch((v-.913-.140*(a-.03)**2)/.039,ops)*bell((a-.03)/.53,ops)
    return fan


def sleeve(a,v,raised,ops=math):
    if raised:
        return (13*pinch((a-.36-.84*v)/.17,ops)*bell((v-.30)/.39,ops)
                +10*pinch((a+.57+.48*v)/.24,ops)*bell(v/.54,ops)
                +9*pinch((v-.44-.24*ops.cos(a-.3))/.09,ops)*bell((a-.14)/1.75,ops))
    # Diagonals fan out from the inside of the lowered elbow.
    flow = 0
    for origin,tilt,mid,reach,depth in [(.18,-.13,-.55,.52,12),(.31,-.15,-.34,.78,19),
                                        (.47,-.10,-.06,.88,17),(.59,-.12,.41,.52,9)]:
        height = origin+tilt*a+.037*ops.cos(4*a+mid)
        flow += depth*pinch((v-height)/.061,ops)*bell((a-mid)/reach,ops)
    flow += 11*pinch((a-.73+.36*v)/.20,ops)*bell((v-.24)/.32,ops)
    return flow
