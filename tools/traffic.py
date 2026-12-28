# -*- coding: utf-8 -*-
"""Недельный трафик из Яндекс.Метрики (счётчик 90016027) — для еженедельной сводки.

    & $py tools\\traffic.py             # последние полные недели (пн–вс) + источники за 28 дней
    & $py tools\\traffic.py --weeks 8   # больше недель
    & $py tools\\traffic.py --days 28   # окно для источников

Данные берутся из Reports API (stat/v1/data) с точностью full.
"""
import argparse
import datetime
import os
import sys

sys.stdout.reconfigure(encoding="utf-8", errors="replace")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ya_api as Y


def stat(token, cid, d1, d2, metrics, dims=None, limit=None, sort=None):
    params = {"id": cid, "date1": str(d1), "date2": str(d2),
              "metrics": metrics, "accuracy": "full"}
    if dims:
        params["dimensions"] = dims
    if limit:
        params["limit"] = limit
    if sort:
        params["sort"] = sort
    return Y.api("%s/stat/v1/data" % Y.METRIKA_API, token, params)


def main():
    ap = argparse.ArgumentParser(description="Трафик Яндекс.Метрики по неделям")
    ap.add_argument("--weeks", type=int, default=6, help="сколько полных недель показать")
    ap.add_argument("--days", type=int, default=28, help="окно для источников, дней")
    a = ap.parse_args()

    cfg = Y.load_env()
    token = Y.get_token(cfg)
    cid = cfg["METRIKA_ID"]
    today = datetime.date.today()
    this_monday = today - datetime.timedelta(days=today.weekday())

    print("Метрика %s, сегодня %s" % (cid, today))
    weeks = []
    for i in range(a.weeks, 0, -1):
        d1 = this_monday - datetime.timedelta(days=7 * i)
        d2 = d1 + datetime.timedelta(days=6)
        t = stat(token, cid, d1, d2,
                 "ym:s:visits,ym:s:users,ym:s:pageviews,ym:s:bounceRate").get("totals", [0] * 4)
        weeks.append((d1, d2, t))

    print("\nпо неделям (пн–вс):")
    print("  %-23s %7s %7s %9s %8s" % ("неделя", "визиты", "люди", "просмотры", "отказы"))
    for d1, d2, t in weeks:
        print("  %s..%s  %7.0f %7.0f %9.0f %7.1f%%" % (d1, d2, *t))
    if len(weeks) >= 2:
        cur, prev = weeks[-1][2][0], weeks[-2][2][0]
        if prev:
            print("  изменение к прошлой неделе: %+.0f%%" % ((cur - prev) / prev * 100))

    # текущая (неполная) неделя — по сегодняшний день
    t = stat(token, cid, this_monday, today,
             "ym:s:visits,ym:s:users,ym:s:pageviews").get("totals", [0] * 3)
    print("  %s..%s  %7.0f %7.0f %9.0f  (неделя идёт)" % (this_monday, today, *t))

    d1 = today - datetime.timedelta(days=a.days - 1)
    print("\nисточники за %d дн (%s..%s):" % (a.days, d1, today))
    rows = stat(token, cid, d1, today, "ym:s:visits", "ym:s:lastTrafficSource", 15, "-ym:s:visits")
    total = sum(r["metrics"][0] for r in rows.get("data", []))
    for r in rows.get("data", []):
        print("  %-24s %5.0f  %4.1f%%" % (r["dimensions"][0]["name"], r["metrics"][0],
                                        r["metrics"][0] / total * 100 if total else 0))

    print("\nпоисковые системы за %d дн:" % a.days)
    rows = stat(token, cid, d1, today, "ym:s:visits", "ym:s:lastSearchEngine", 10, "-ym:s:visits")
    for r in rows.get("data", []):
        print("  %-24s %5.0f" % (r["dimensions"][0]["name"], r["metrics"][0]))


if __name__ == "__main__":
    main()
