"""Shop pressure test, not a grant of gold or a runtime inventory."""

from math import isclose

from first_floor_gold import income, mean


BASE = {
    "common": 12, "rare": 18, "precious": 24, "legend": 36,
    "sauce": 30, "special": 42, "event": 24, "bottle": 6,
}
# Relative weights in turkon/floors/rules_default.tres. This is the whole
# generated floor, NOT a guarantee that the shop comes after these fights.
FIGHTS = {3: 5, 4: 10, 5: 60, 6: 13, 7: 7, 8: 5}


def price(key, depth, paid=0):
    """paid = successful bottle purchases by this seat on this floor."""
    if depth not in (1, 2, 3, 4) or paid < 0 or (paid and key != "bottle"):
        raise ValueError((key, depth, paid))
    return BASE[key] * (depth + 1) // 2 * 2**paid


def affordability(seats, rooms, start=5):
    """Shared pickups mean equal unmodified wallets are correlated."""
    dist = income(seats, rooms)
    rare = price("rare", 1)
    demand = sum(p * ((start + gold) // rare) for gold, p in dist.items())
    three = sum(p for gold, p in dist.items() if start + gold >= 3 * rare)
    return start + mean(dist), seats * demand, three


def verify():
    expected_totals = (90, 135, 180, 225)
    for depth, total in enumerate(expected_totals, 1):
        bottles = [price("bottle", depth, i) for i in range(4)]
        assert sum(bottles) == total
        assert sum(bottles[:2]) == price("rare", depth)
        assert sum(bottles[:3]) == price("special", depth)
        assert price("legend", depth) == 2 * price("rare", depth)
        assert price("event", depth) == price("precious", depth)
        assert price("sauce", depth) == price("rare", depth) + price("common", depth)
    assert isclose(mean(income(1, 1)), 6.18, abs_tol=.005)
    assert sum(FIGHTS.values()) == 100


if __name__ == "__main__":
    verify()
    for key in BASE:
        print(key, [price(key, d) for d in range(1, 5)])
    for depth in range(1, 5):
        charges = [price("bottle", depth, k) for k in range(4)]
        print(f"F{depth} bottles {charges}, total {sum(charges)}")
    for seats in (1, 4):
        for start in (5, 10):
            totals = [0., 0., 0.]
            for rooms, weight in FIGHTS.items():
                row = affordability(seats, rooms, start)
                for i, value in enumerate(row):
                    totals[i] += weight * value / 100
                if rooms in (5, 8):
                    print(f"{seats}P start={start}, {rooms} fights: wallet={row[0]:.2f}, "
                          f"team rare units={row[1]:.2f}, P(3 each)={row[2]:.2%}")
            print(f"{seats}P start={start}, weighted: wallet={totals[0]:.2f}, "
                  f"team rare units={totals[1]:.2f}, P(3 each)={totals[2]:.2%}")
    # A deliberate stress case, not a forecast for the as-yet unpriced sources.
    for depth, gross in ((1, 80), (2, 120)):
        spend = price("event", depth) + price("rare", depth) + price("bottle", depth)
        print(f"F{depth} stress budget={gross}, contract + rare + bottle={spend}, net={gross-spend}")
