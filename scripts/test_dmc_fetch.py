"""Run: python3 scripts/test_dmc_fetch.py

scripts/fixtures/bulletin_2026-12-03.txt is the real `pdftotext -layout` output of the DMC
bulletin of 3-Dec-2026 09:30. If DMC changes the layout, save a new fixture and extend these tests.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import dmc_fetch as d  # noqa: E402

SINGLE_SPACE = """\
Islandwide Water Level & Rainfall Situation in Major Rivers
DATE :   3-Dec-2026        TIME :   9:30 AM
  River Basin  Tributory/River   Station  Unit  Alert  Minor  Major   Level at  Level at   Remarks
                                                                        8:00 AM   9:00 AM
Kelani Ganga Nagalagam Street ft 4.00 5.00 7.00 2.35 2.35 Normal -
Kelani Ganga Hanwella m 6.50 7.50 9.50 3.33 3.23 Normal 28.9
Kelani Ganga Glencourse m 15.00 15.50 19.00 10.75 10.62 Normal 87.7
Gurugoda Oya Holombuwa m 3.00 4.00 6.00 0.95 0.93 Normal 57.6
Mahaweli Ganga Peradeniya m 5.00 7.00 9.00 2.62 2.60 Normal 13.5
"""

WIDE = """\
DATE :  3-Dec-2026     TIME :  9:30 AM
      8:00 AM   9:00 AM
Kalu Ganga       Putupaula      m   3.00  4.00  5.00   1.20   1.23   Normal   Rising   21.8
"""


def test_single_space_rows():
    r = d.parse(SINGLE_SPACE)
    by = {s["key"]: s for s in r["stations"]}
    assert len(by) == 5
    p = by["mahaweli_ganga_peradeniya"]
    assert (p["alert"], p["minor"], p["major"]) == (5.0, 7.0, 9.0)
    assert [x["level"] for x in p["readings"]] == [2.62, 2.6]
    assert p["river"] == "Mahaweli Ganga" and p["station"] == "Peradeniya"
    assert by["gurugoda_oya_holombuwa"]["river"] == "Gurugoda Oya"


def test_feet_converted_to_metres():
    s = {x["key"]: x for x in d.parse(SINGLE_SPACE)["stations"]}["kelani_ganga_nagalagam_street"]
    assert s["unit"] == "ft" and abs(s["alert"] - 1.219) < 0.001 and abs(s["readings"][0]["level"] - 0.716) < 0.001


def test_times():
    r = d.parse(SINGLE_SPACE)
    assert r["issued"].startswith("2026-12-03T09:30")
    assert [x["time"][11:16] for x in r["stations"][0]["readings"]] == ["08:00", "09:00"]


def test_wide_columns_and_trend():
    s = d.parse(WIDE)["stations"][0]
    assert (s["river"], s["station"], s["trend"], s["rain24h"]) == ("Kalu Ganga", "Putupaula", "Rising", 21.8)


def test_ignores_non_rows():
    assert d.parse("hello\nTotal 12 34 56\n")["stations"] == []


REAL = (Path(__file__).parent / "fixtures" / "bulletin_2026-12-03.txt").read_text()


def test_real_bulletin_has_all_39_stations():
    r = d.parse(REAL)
    by = {x["key"]: x for x in r["stations"]}
    assert len(by) == 39
    assert r["issued"].startswith("2026-12-03T09:30")
    p = by["mahaweli_ganga_peradeniya"]
    assert (p["alert"], p["minor"], p["major"]) == (5.0, 7.0, 9.0)
    assert [(x["time"][11:16], x["level"]) for x in p["readings"]] == [("08:00", 2.62), ("09:00", 2.6)]


def test_real_bulletin_tricky_rows():
    by = {x["key"]: x for x in d.parse(REAL)["stations"]}
    assert by["mahaweli_ganga_weraganthota"]["readings"][0]["level"] == -1.74  # below gauge zero
    k = by["kuda_ganga_kalawellawa_millakanda"]  # name wrapped over three lines
    assert (k["river"], k["station"]) == ("Kuda Ganga", "Kalawellawa - Millakanda")
    assert by["mukunu_oya_yaka_wewa"]["river"] == "Mukunu Oya"  # basin label stripped
    n = by["nilwala_ganga_panadugama"]
    assert (n["remarks"], n["trend"]) == ("Alert", "Falling")
    assert not [x for x in by.values() if len(x["river"]) < 4]


if __name__ == "__main__":
    for name, fn in list(globals().items()):
        if name.startswith("test_"):
            fn()
            print("ok", name)
