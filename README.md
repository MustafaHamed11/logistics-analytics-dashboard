# 🚛 Logistics Analytics Dashboard

**Data Engineering & Data Analysis portfolio project** — an interactive
fleet & transport operations dashboard with an end-to-end ETL pipeline,
star-schema warehouse, SQL KPI layer, and a Power BI version.

> ⚠️ All bundled data is **sample data** (320 vehicles, 280 drivers, 45 routes,
> ~11,900 trips over 24 months, 8 Saudi regions). Plate codes, driver and
> client names are fictional. Upload your own CSV/Excel/JSON in the dashboard
> or swap the sample CSVs to analyse real operations.

## 📸 Screenshots

| Executive Overview | Trips & Routes |
|---|---|
| ![Executive Overview](docs/screenshots/01-executive-overview.png) | ![Trips & Routes](docs/screenshots/02-trips-routes.png) |
| **Fleet & Vehicles** | **Drivers** |
| ![Fleet & Vehicles](docs/screenshots/03-fleet-vehicles.png) | ![Drivers](docs/screenshots/04-drivers.png) |
| **Fuel & Maintenance** | **Cost & Revenue** |
| ![Fuel & Maintenance](docs/screenshots/05-fuel-maintenance.png) | ![Cost & Revenue](docs/screenshots/06-cost-revenue.png) |

## ✨ Features

- **6 analysis views**: Executive Overview · Trips & Routes · Fleet & Vehicles ·
  Drivers · Fuel & Maintenance · Cost & Revenue
- **Instant data upload**: drag-and-drop CSV / Excel / JSON (trips, vehicles,
  drivers, fuel, maintenance, or one combined file), automatic
  **English/Arabic column mapping** with manual-mapping preview and
  data-quality warnings — every KPI, chart, filter, alert and insight
  recalculates immediately. KPIs your file cannot support show
  "Not available" instead of invented numbers. Data is parsed in the
  browser only (session-only, never sent to a server).
- Global filters (date, region, vehicle type, route type, client sector,
  status…), MoM/YoY deltas, sparklines, heatmaps, rankings, expiry alerts,
  insights panel, CSV export, light/dark Purple Glassmorphism UI.
- **Python ETL** (`etl/pipeline.py`): EN/AR header normalization, cleaning,
  de-duplication, DQ checks, SQLite star-schema load, KPI JSON export.
- **SQL layer** (`sql/`): star-schema DDL + 10 KPI queries (window-function
  driver/route rankings, fuel L/100km, expiry alerts…).
- **Power BI version** (`powerbi/`): PBIP project — 6-page report, TMDL
  semantic model, ~29 DAX measures — plus a sample-data kit.
  See [`powerbi/README.md`](powerbi/README.md).

## 📊 KPI Framework

| KPI | Formula |
|---|---|
| Completion Rate % | Completed Trips / Total Trips × 100 |
| On-Time Performance (OTP) % | On-Time Trips (delay ≤ 10 min) / Completed Trips × 100 |
| Avg Delay | Average delay minutes on completed trips |
| Load Factor % | Passengers / Capacity × 100 |
| Empty KM % | Empty KM / Actual KM × 100 |
| Fleet Utilization % | Vehicles Used / Active Vehicles × 100 |
| Vehicle Availability % | Active Vehicles / Total Vehicles × 100 |
| Fuel Consumption | Fuel Liters / Actual KM × 100 (L/100km) |
| MTTR | Corrective Downtime Hours / Breakdowns |
| MTBF | Operating Hours (proxy) / Breakdowns — see `powerbi/measures.dax` |
| Cost per KM | Total Trip Cost / Actual KM |
| Revenue per KM | Total Revenue / Actual KM |
| Gross Margin % | (Revenue − Trip Cost) / Revenue × 100 |

Sample-data check (ETL run): 11,900 trips · completion 96.59% · OTP 83.93% ·
empty km 11.96% · load factor 69.81% · fuel 16.42 L/100km ·
margin 25.51% · cost/km SAR 2.445 · revenue/km SAR 3.283.

## 🏗️ Architecture

```mermaid
flowchart LR
    A[CSV / Excel / JSON<br/>trips · vehicles · drivers<br/>fuel · maintenance] --> B[Python ETL<br/>EN/AR mapping · cleaning<br/>dedup · DQ checks]
    B --> C[(Star Schema Warehouse<br/>fact_trips · fact_fuel<br/>fact_maintenance + dims)]
    C --> D[SQL KPI Queries]
    C --> E[Power BI<br/>DAX semantic model]
    A --> F[Web Dashboard<br/>instant upload + recalc]
```

Star schema details: [`docs/data-model.md`](docs/data-model.md) ·
DDL: [`sql/schema.sql`](sql/schema.sql) · Queries: [`sql/kpi_queries.sql`](sql/kpi_queries.sql)

## 🛠️ Tech Stack

Python (ETL) · SQL (SQLite star schema) · Power BI / DAX / Power Query ·
JavaScript + HTML/CSS (Glassmorphism dashboard) · CSV/Excel/JSON ingestion

## ▶️ Run It

**Web dashboard** — open `index.html` in any browser (standalone, no build),
or serve the folder / enable GitHub Pages. Use **Upload Data** to load your
own files; templates are in [`data/templates/`](data/templates/).

**ETL pipeline**
```bash
python etl/pipeline.py --input-dir powerbi/sample-data --db out/logistics.db --kpi-out out/kpis.json
sqlite3 out/logistics.db < sql/kpi_queries.sql
```
Excel input additionally needs `pip install openpyxl`; CSV uses only the
Python standard library.

**Power BI** — open `powerbi/LogisticsAnalytics.pbip` in Power BI Desktop,
set the `pDataFolder` parameter to the `powerbi/sample-data` folder,
Refresh, then *Save As* `.pbix`. Full steps in
[`powerbi/README.md`](powerbi/README.md). *(PBIP files are JSON-validated;
not yet opened in Power BI Desktop — no pre-built .pbix is included.)*

## 📁 Project Structure

```
├── index.html                  # standalone interactive dashboard
├── etl/pipeline.py             # Python ETL + DQ + KPI export
├── sql/                        # schema.sql · kpi_queries.sql
├── docs/                       # data-model.md · screenshots/
├── data/templates/             # upload templates (trips/vehicles/drivers/fuel/maintenance)
└── powerbi/                    # PBIP project + DAX + sample-data kit
```

## 👤 Author

**Mostafa Mohamed Mostafa Hamed** — Data Analyst · BI Developer
(SQL · Python · Power BI) · [GitHub @MustafaHamed11](https://github.com/MustafaHamed11)

## Contributors

Built by **Mostafa Mohamed Mostafa Hamed** ([@MustafaHamed11](https://github.com/MustafaHamed11)) with **WOLF**, his Muse AI pair-programming assistant. See [CONTRIBUTORS.md](CONTRIBUTORS.md).

