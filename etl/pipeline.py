#!/usr/bin/env python3
"""
Logistics Analytics ETL pipeline (portfolio project — sample data only).

Ingests trips / vehicles / drivers / routes / clients / fuel / maintenance
from CSV or Excel, normalizes English + Arabic headers, cleans and
de-duplicates, runs data-quality checks, loads a SQLite star schema
(sql/schema.sql), and exports headline KPIs as JSON.

Usage:
  python etl/pipeline.py --input-dir powerbi/sample-data --db out/logistics.db --kpi-out out/kpis.json
  python etl/pipeline.py --input-dir data/templates --db out/test.db
Excel (.xlsx) input needs openpyxl (pip install openpyxl); CSV needs only stdlib.
"""
import argparse, csv, json, re, sqlite3
from datetime import date, datetime
from pathlib import Path

HEADER_MAP = {
    # canonical: accepted English/Arabic synonyms (lower-cased, trimmed)
    "trip_id": ["trip_id","trip id","رقم الرحلة"], "trip_date": ["trip_date","trip date","date","تاريخ الرحلة","التاريخ"],
    "vehicle_id": ["vehicle_id","vehicle id","رقم المركبة","المركبة"], "driver_id": ["driver_id","driver id","رقم السائق","السائق"],
    "route_id": ["route_id","route id","رقم المسار","المسار"], "client_id": ["client_id","client id","رقم العميل","العميل"],
    "region": ["region","المنطقة"], "planned_km": ["planned_km","planned km","المسافة المخططة"],
    "actual_km": ["actual_km","actual km","distance_km","المسافة الفعلية","المسافة"],
    "empty_km": ["empty_km","empty km","كيلومترات فارغة"], "passengers": ["passengers","عدد الركاب","الركاب"],
    "capacity": ["capacity","السعة"], "delay_minutes": ["delay_minutes","delay","التأخير","دقائق التأخير"],
    "on_time_flag": ["on_time_flag","on time","في الموعد"], "completed_flag": ["completed_flag","completed","مكتملة"],
    "status": ["status","الحالة"], "revenue_sar": ["revenue_sar","revenue","الإيراد","الإيرادات"],
    "trip_cost_sar": ["trip_cost_sar","trip cost","cost_sar","تكلفة الرحلة","التكلفة"],
    "plate_code": ["plate_code","plate","رقم اللوحة","اللوحة"], "vehicle_type": ["vehicle_type","vehicle type","نوع المركبة"],
    "model_year": ["model_year","model year","سنة الصنع","الموديل"], "depot": ["depot","المستودع","الموقف"],
    "registration_expiry": ["registration_expiry","registration expiry","انتهاء الاستمارة"],
    "insurance_expiry": ["insurance_expiry","insurance expiry","انتهاء التأمين"],
    "inspection_expiry": ["inspection_expiry","inspection expiry","انتهاء الفحص"],
    "odometer_km": ["odometer_km","odometer","عداد المسافة","الممشى"],
    "driver_name": ["driver_name","driver name","اسم السائق"], "license_expiry": ["license_expiry","license expiry","انتهاء الرخصة"],
    "experience_years": ["experience_years","experience","سنوات الخبرة","الخبرة"], "rating": ["rating","التقييم"],
    "route_name": ["route_name","route name","اسم المسار"], "origin": ["origin","from","من","نقطة الانطلاق"],
    "destination": ["destination","to","إلى","الوجهة"], "distance_km": ["distance_km","route distance"],
    "route_type": ["route_type","route type","نوع المسار"],
    "client_name": ["client_name","client name","اسم العميل"], "sector": ["sector","القطاع"],
    "fuel_id": ["fuel_id","fuel id","رقم التموين"], "fuel_date": ["fuel_date","fuel date","تاريخ التموين"],
    "liters": ["liters","litres","اللترات","كمية الوقود"],
    "maintenance_id": ["maintenance_id","maintenance id","رقم الصيانة"],
    "maintenance_date": ["maintenance_date","maintenance date","تاريخ الصيانة"],
    "maintenance_type": ["maintenance_type","maintenance type","نوع الصيانة"], "category": ["category","الفئة"],
    "downtime_hours": ["downtime_hours","downtime","ساعات التوقف","التوقف"],
    "next_service_date": ["next_service_date","next service","الصيانة القادمة"],
}
SYN = {s: canon for canon, syns in HEADER_MAP.items() for s in syns}
STATUS_MAP = {"completed":"Completed","مكتملة":"Completed","cancelled":"Cancelled","ملغاة":"Cancelled",
              "no-show":"No-show","active":"Active","نشطة":"Active","نشط":"Active",
              "maintenance":"Maintenance","صيانة":"Maintenance","inactive":"Inactive","غير نشطة":"Inactive",
              "on leave":"On Leave","إجازة":"On Leave","in progress":"In Progress","قيد التنفيذ":"In Progress"}
AR_DIGITS = str.maketrans("٠١٢٣٤٥٦٧٨٩", "0123456789")

def norm_header(h): return SYN.get(str(h).strip().lower().translate(AR_DIGITS),
                                   str(h).strip().lower().replace(" ", "_"))
def to_float(v):
    if v in (None, ""): return 0.0
    try: return float(re.sub(r"[^0-9.\-]", "", str(v).translate(AR_DIGITS).replace(",", "")) or 0)
    except ValueError: return 0.0
def to_int(v):
    try: return int(to_float(v))
    except Exception: return 0
def to_flag(v, default=0):
    if isinstance(v, bool): return int(v)
    s = str(v).strip().lower()
    if s in ("1","true","yes","نعم","y"): return 1
    if s in ("0","false","no","لا","n",""): return 0
    return default
def to_date(v):
    if v in (None, ""): return None
    if isinstance(v, datetime): return v.date()
    if isinstance(v, date): return v
    s = str(v).strip().translate(AR_DIGITS)[:10]
    for fmt in ("%Y-%m-%d", "%d/%m/%Y", "%m/%d/%Y", "%Y/%m/%d"):
        try: return datetime.strptime(s, fmt).date()
        except ValueError: pass
    return None
def iso(v):
    d = to_date(v); return d.isoformat() if d else None
def norm_status(v): return STATUS_MAP.get(str(v).strip().lower(), str(v).strip() or None)

def read_rows(path):
    if path.suffix.lower() in (".xlsx", ".xls"):
        from openpyxl import load_workbook  # optional dependency
        ws = load_workbook(path, read_only=True, data_only=True).active
        rows = list(ws.iter_rows(values_only=True)); head = [norm_header(h) for h in rows[0]]
        return [dict(zip(head, r)) for r in rows[1:] if any(x is not None for x in r)]
    with open(path, newline="", encoding="utf-8-sig") as f:
        return [{norm_header(k): v for k, v in r.items()} for r in csv.DictReader(f)]

def find_file(folder, *stems):
    for p in sorted(Path(folder).iterdir()):
        if p.suffix.lower() in (".csv", ".xlsx", ".xls") and any(s in p.stem.lower() for s in stems):
            return p
    return None

def dedup(rows, key, report, name):
    seen, out = set(), []
    for r in rows:
        k = str(r.get(key, ""))
        if k and k in seen:
            report["duplicates_removed"][name] = report["duplicates_removed"].get(name, 0) + 1; continue
        seen.add(k); out.append(r)
    return out

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--input-dir", required=True)
    ap.add_argument("--db", default="out/logistics.db"); ap.add_argument("--kpi-out", default="")
    ap.add_argument("--schema", default=str(Path(__file__).resolve().parent.parent / "sql" / "schema.sql"))
    a = ap.parse_args(); report = {"files": {}, "duplicates_removed": {}, "issues": []}
    specs = [("trips", ("trips",)), ("vehicles", ("vehicles",)), ("drivers", ("drivers",)),
             ("routes", ("routes",)), ("clients", ("clients",)), ("fuel", ("fuel",)),
             ("maintenance", ("maintenance",))]
    data = {}
    for name, stems in specs:
        p = find_file(a.input_dir, *stems)
        data[name] = read_rows(p) if p else []; report["files"][name] = str(p) if p else None
    trips = dedup(data["trips"], "trip_id", report, "trips")
    vehicles = dedup(data["vehicles"], "vehicle_id", report, "vehicles")
    drivers = dedup(data["drivers"], "driver_id", report, "drivers")
    routes = dedup(data["routes"], "route_id", report, "routes")
    clients = dedup(data["clients"], "client_id", report, "clients")
    fuel = dedup(data["fuel"], "fuel_id", report, "fuel")
    maint = dedup(data["maintenance"], "maintenance_id", report, "maintenance")

    # derive dimension stubs from trips when a dimension file is missing (orphan IDs reported)
    known = {"vehicle": {v.get("vehicle_id") for v in vehicles}, "driver": {d.get("driver_id") for d in drivers},
             "route": {r.get("route_id") for r in routes}, "client": {c.get("client_id") for c in clients}}
    for src_name, src in [("trips", trips), ("fuel", fuel), ("maintenance", maint)]:
        for t in src:
            for kind, key, bucket in [("vehicle","vehicle_id",vehicles),("driver","driver_id",drivers),
                                      ("route","route_id",routes),("client","client_id",clients)]:
                vid = t.get(key)
                if vid and vid not in known[kind]:
                    known[kind].add(vid); bucket.append({key: vid})
                    report["issues"].append(f"orphan {kind}_id {vid} in {src_name} — stub dimension row created")

    db = Path(a.db); db.parent.mkdir(parents=True, exist_ok=True)
    if db.exists(): db.unlink()
    con = sqlite3.connect(db); con.executescript(Path(a.schema).read_text(encoding="utf-8"))
    dates = set()
    def date_key(d):
        if not d: return None
        k = int(d.strftime("%Y%m%d"))
        if k not in dates:
            dates.add(k)
            con.execute("INSERT OR IGNORE INTO dim_date VALUES (?,?,?,?,?,?,?)",
                        (k, d.isoformat(), d.year, (d.month-1)//3+1, d.month, d.strftime("%B"), d.strftime("%Y-%m")))
        return k

    regions = sorted({r.get("region") for r in vehicles+drivers+routes+clients+trips if r.get("region")})
    for i, r in enumerate(regions, 1):
        con.execute("INSERT OR IGNORE INTO dim_region VALUES (?,?)", (i, r))
    for v in vehicles:
        con.execute("INSERT OR REPLACE INTO dim_vehicle VALUES (?,?,?,?,?,?,?,?,?,?,?,?)",
            (v.get("vehicle_id"), v.get("plate_code"), v.get("vehicle_type"), to_int(v.get("capacity")),
             to_int(v.get("model_year")), v.get("region"), v.get("depot"), norm_status(v.get("status")),
             iso(v.get("registration_expiry")), iso(v.get("insurance_expiry")),
             iso(v.get("inspection_expiry")), to_float(v.get("odometer_km"))))
    for d in drivers:
        con.execute("INSERT OR REPLACE INTO dim_driver VALUES (?,?,?,?,?,?,?,?)",
            (d.get("driver_id"), d.get("driver_name"), d.get("region"), d.get("depot"),
             norm_status(d.get("status")), iso(d.get("license_expiry")),
             to_int(d.get("experience_years")), to_float(d.get("rating"))))
    for r in routes:
        con.execute("INSERT OR REPLACE INTO dim_route VALUES (?,?,?,?,?,?,?)",
            (r.get("route_id"), r.get("route_name"), r.get("origin"), r.get("destination"),
             r.get("region"), to_float(r.get("distance_km") or r.get("actual_km")), r.get("route_type")))
    for c in clients:
        con.execute("INSERT OR REPLACE INTO dim_client VALUES (?,?,?,?)",
            (c.get("client_id"), c.get("client_name"), c.get("sector"), c.get("region")))

    bad_dates = 0
    for t in trips:
        d = to_date(t.get("trip_date"))
        if not d: bad_dates += 1
        completed = to_flag(t.get("completed_flag"), 1 if norm_status(t.get("status")) == "Completed" else 0)
        delay = to_int(t.get("delay_minutes"))
        on_time = to_flag(t.get("on_time_flag"), 1 if completed and delay <= 10 else 0)
        con.execute("INSERT OR REPLACE INTO fact_trips VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)",
            (t.get("trip_id"), date_key(d), t.get("vehicle_id"), t.get("driver_id"), t.get("route_id"),
             t.get("client_id"), t.get("region"), to_float(t.get("planned_km")), to_float(t.get("actual_km")),
             to_float(t.get("empty_km")), to_int(t.get("passengers")), to_int(t.get("capacity")),
             delay, on_time, completed, norm_status(t.get("status")),
             to_float(t.get("revenue_sar")), to_float(t.get("trip_cost_sar"))))
    if bad_dates: report["issues"].append(f"{bad_dates} trips with unparseable trip_date (loaded with NULL date_key)")
    for f in fuel:
        con.execute("INSERT OR REPLACE INTO fact_fuel VALUES (?,?,?,?,?,?,?)",
            (f.get("fuel_id"), date_key(to_date(f.get("fuel_date"))), f.get("vehicle_id"),
             f.get("driver_id"), to_float(f.get("liters")), to_float(f.get("cost_sar")),
             to_float(f.get("odometer_km"))))
    for m in maint:
        con.execute("INSERT OR REPLACE INTO fact_maintenance VALUES (?,?,?,?,?,?,?,?,?)",
            (m.get("maintenance_id"), date_key(to_date(m.get("maintenance_date"))), m.get("vehicle_id"),
             m.get("maintenance_type"), m.get("category"), to_float(m.get("cost_sar")),
             to_float(m.get("downtime_hours")), norm_status(m.get("status")), iso(m.get("next_service_date"))))
    con.commit()

    q = lambda sql: con.execute(sql).fetchone()[0]
    total = q("SELECT COUNT(*) FROM fact_trips") or 0
    completed = q("SELECT COALESCE(SUM(completed_flag),0) FROM fact_trips") or 0
    km = q("SELECT COALESCE(SUM(actual_km),0) FROM fact_trips") or 0
    revenue = q("SELECT COALESCE(SUM(revenue_sar),0) FROM fact_trips") or 0
    cost = q("SELECT COALESCE(SUM(trip_cost_sar),0) FROM fact_trips") or 0
    liters = q("SELECT COALESCE(SUM(liters),0) FROM fact_fuel") or 0
    breakdowns = q("SELECT COUNT(*) FROM fact_maintenance WHERE maintenance_type='Corrective'") or 0
    downtime = q("SELECT COALESCE(SUM(downtime_hours),0) FROM fact_maintenance WHERE maintenance_type='Corrective'") or 0
    kpis = {
        "total_trips": total, "completed_trips": completed,
        "completion_rate_pct": round(100*completed/total, 2) if total else None,
        "otp_pct": round(100*(q("SELECT COALESCE(SUM(on_time_flag),0) FROM fact_trips") or 0)/completed, 2) if completed else None,
        "avg_delay_minutes": round(q("SELECT COALESCE(AVG(delay_minutes),0) FROM fact_trips WHERE completed_flag=1") or 0, 1),
        "total_km": round(km), "empty_km_pct": round(100*(q("SELECT COALESCE(SUM(empty_km),0) FROM fact_trips") or 0)/km, 2) if km else None,
        "load_factor_pct": round(100*(q("SELECT COALESCE(SUM(passengers),0) FROM fact_trips") or 0) /
                                 max(1, q("SELECT COALESCE(SUM(capacity),0) FROM fact_trips") or 1), 2),
        "vehicles": q("SELECT COUNT(*) FROM dim_vehicle"), "drivers": q("SELECT COUNT(*) FROM dim_driver"),
        "fuel_liters": round(liters), "fuel_l_per_100km": round(100*liters/km, 2) if km else None,
        "maintenance_events": q("SELECT COUNT(*) FROM fact_maintenance"), "breakdowns": breakdowns,
        "mttr_hours": round(downtime/breakdowns, 1) if breakdowns else None,
        "revenue_sar": round(revenue), "trip_cost_sar": round(cost),
        "gross_margin_sar": round(revenue-cost),
        "margin_pct": round(100*(revenue-cost)/revenue, 2) if revenue else None,
        "cost_per_km": round(cost/km, 3) if km else None,
        "revenue_per_km": round(revenue/km, 3) if km else None,
    }
    report["rows_loaded"] = {"trips": total, "vehicles": kpis["vehicles"], "drivers": kpis["drivers"],
                             "routes": q("SELECT COUNT(*) FROM dim_route"), "clients": q("SELECT COUNT(*) FROM dim_client"),
                             "fuel": q("SELECT COUNT(*) FROM fact_fuel"),
                             "maintenance": kpis["maintenance_events"]}
    print(json.dumps({"kpis": kpis, "report": report}, ensure_ascii=False, indent=2))
    if a.kpi_out:
        p = Path(a.kpi_out); p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(json.dumps({"kpis": kpis, "report": report}, ensure_ascii=False, indent=2), encoding="utf-8")

if __name__ == "__main__":
    main()
