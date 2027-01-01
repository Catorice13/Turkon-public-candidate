"""Offline trial only. Enumerate the income distribution of one wallet."""

from math import ceil, floor, isclose
from statistics import NormalDist


LOW = {0: .80, 1: .18, 2: .02}
HIGH = {0: .75, 1: .225, 2: .025}
CHEST = {3: .20, 4: .43, 5: .27, 7: .10}
PIECE_DROP = .15


def add(left, right):
    """Sum of two independent draws."""
    result = {}
    for a, p in left.items():
        for b, q in right.items():
            result[a + b] = result.get(a + b, 0) + p * q
    return result


def repeat(draw, count):
    result = {0: 1}
    for _ in range(count):
        result = add(result, draw)
    return result


def budgets(seats):
    # Only standard rooms. Round to the nearest in-band quarter point.
    scale = 1.13 ** (seats - 1)
    bell = NormalDist(6.18 * scale, .25 * scale)
    lo, hi = 5.68 * scale, 6.68 * scale
    first, last = ceil(lo * 4), floor(hi * 4)
    for points in range(first, last + 1):
        a = lo if points == first else (points - .5) / 4
        b = hi if points == last else (points + .5) / 4
        # Split at the same solo draw for all party sizes, before rounding.
        for count, start, end in ((5, a, min(b, 6 * scale)), (6, max(a, 6 * scale), b)):
            if start < end:
                weight = (bell.cdf(end) - bell.cdf(start)) / (bell.cdf(hi) - bell.cdf(lo))
                yield points, count, weight


def enemies(seats):
    result = {}
    for points, solo, weight in budgets(seats):
        # One cost-equivalent roster for estimating gold, not actual spawn logic.
        size = solo if seats == 1 else min(points // 4, floor(1.45 * solo))
        high = points - 4 * size
        assert 0 <= high <= size
        drops = add(repeat(LOW, size - high), repeat(HIGH, high))
        for amount, p in drops.items():
            result[amount] = result.get(amount, 0) + p * weight
    return result


def income(seats, rooms=4, broken=3, chance=PIECE_DROP, opening=False):
    assert not opening or seats == 1
    base = add(CHEST, repeat({0: 1 - chance, 1: chance}, broken))
    result = repeat(add(base, enemies(seats)), rooms - int(opening))
    if opening:
        result = add(result, add(base, add(repeat(LOW, 4), HIGH)))
    assert isclose(sum(result.values()), 1)
    return result


def mean(dist):
    return sum(n * p for n, p in dist.items())


def quantile(dist, threshold):
    total = 0
    for n in sorted(dist):
        total += dist[n]
        if total >= threshold:
            return n


def describe(label, dist):
    pct = [quantile(dist, q) for q in (.1, .5, .9)]
    print(f"{label}: mean={mean(dist):.4f}, p10/50/90={pct}")


if __name__ == "__main__":
    for seats in range(1, 5):
        drops = mean(enemies(seats))
        assert isclose(drops, .22 * sum(k / 4 * w for k, _, w in budgets(seats)))
        print(f"{seats}P: enemies={drops:.4f}/room")
        describe("4 standard", income(seats))
    describe("Opening + 3", income(1, opening=True))
    for count in (0, 3, 6, 7, 8, 9):
        dist = income(1, broken=count)
        describe(f"{count} broken per room", dist)
        for price in (24, 30):
            odds = sum(p for n, p in dist.items() if n + 5 >= price)
            print(f"5 start, price {price}: {odds:.1%}")
    for rate in (.12, .15, .18):
        print(f"p={rate:.0%}: 3 vs 7 broken, 4 rooms",
              [round(mean(income(1, broken=n, chance=rate)), 2) for n in (3, 7)])
    for rooms in range(1, 5):
        dist = income(1, rooms)
        for start in (5, 10):
            for price in (18, 24, 30):
                odds = sum(p for n, p in dist.items() if n + start >= price)
                print(f"{rooms} rooms, {start} start, price {price}: {odds:.1%}")
