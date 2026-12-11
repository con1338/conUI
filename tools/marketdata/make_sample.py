#!/usr/bin/env python3
"""Write a Data.lua for EldoUI_MarketData with made-up but realistically sized prices.

  python3 tools/marketdata/make_sample.py OUT.lua [--items 7500] [--days 14] [--seed 1] [--at UNIX]

The file keeps the byte-exact rules of docs/wiki/auction-market-data.md
(version 1), the format the price server renders; its first line's tag is
sample-<seed> (the data are made up, not real prices). Three houses (Alliance, Horde, Neutral of
Region-PvE), each with --items items: about 85 % listed in the last scan, the
others only with daily lows. Prices spread from a few copper to a few thousand
gold, so the line lengths match a real auction house. Used by the offline test
(test_market_data.lua) and to measure load time and memory with lua5.1.
"""
import argparse
import random
import time

HOUSES = ("Region-PvE - Alliance", "Region-PvE - Horde", "Region-PvE - Neutral")


def house_lines(rng, items, days):
    lines = []
    ids = sorted(rng.sample(range(700, 25000), items))
    for item in ids:
        base = int(min(5e7, max(1, rng.lognormvariate(9.2, 2.2))))   # copper; median about 1 gold
        lows = []
        for _ in range(days):
            if rng.random() < 0.7:
                lows.append(str(max(1, int(base * rng.uniform(0.75, 1.3)))))
            else:
                lows.append("")
        while lows and lows[-1] == "":
            lows.pop()
        if rng.random() < 0.85:
            price = max(1, int(base * rng.uniform(0.6, 1.2)))
            units = rng.randint(1, 3000) if base < 20000 else rng.randint(1, 12)
            offers = max(1, min(units, rng.randint(1, 80)))
            head = "%d,%d,%d,%d" % (item, price, units, offers)
            # d0 is the lowest price of the scan's day, the scan included.
            if not lows:
                lows = [str(price)]
            elif lows[0] == "" or int(lows[0]) > price:
                lows[0] = str(price)
        else:
            if not lows:
                lows = [str(base)]
            head = "%d,,," % item
        lines.append(head + ("," + ",".join(lows) if lows else ""))
    return lines


def render(items, days, seed, at):
    rng = random.Random(seed)
    out = ["-- EldoUI_MarketData 1 sample-%d" % seed,
           "EldoUI_MarketData = {",
           "\tversion = 1,",
           "\tmade = %d," % (at + 120),
           "\tdays = %d," % days,
           "\thouses = {"]
    for index, key in enumerate(HOUSES):
        scanned = at - index * 60
        lines = house_lines(rng, items, days)
        out.append("\t\t{ key = \"%s\", at = %d, day = %d, items = %d, data = [[" % (key, scanned, scanned // 86400, len(lines)))
        out.extend(lines)  # an empty house: "data = [[" and "]] }," on consecutive lines
        out.append("]] },")
    out.append("\t},")
    out.append("}")
    out.append("-- end")
    return "\n".join(out) + "\n"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("out")
    parser.add_argument("--items", type=int, default=7500)
    parser.add_argument("--days", type=int, default=14)
    parser.add_argument("--seed", type=int, default=1)
    parser.add_argument("--at", type=int, default=int(time.time()))
    args = parser.parse_args()
    with open(args.out, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(render(args.items, args.days, args.seed, args.at))


if __name__ == "__main__":
    main()
