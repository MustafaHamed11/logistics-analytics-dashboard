# Power BI Version — Logistics Analytics Dashboard

Two ways to use this in Power BI Desktop. **No fake `.pbix` is included** — a real `.pbix` can only be produced by Power BI Desktop itself; you create it in step 5 below with Save As.

> Validation level (honest): the PBIP below was authored as text (PBIR JSON + TMDL) following Microsoft's documented Power BI Project format, mirroring the Healthcare Insurance Analytics package in this portfolio. Every JSON file was machine-validated for syntax, and cross-references were checked by script (visuals → measures/columns, relationships → tables/columns, TMDL columns → the CSV schema, `measures.dax` ↔ TMDL measures). It was **not** opened in Power BI Desktop during authoring (authored on Linux, where Desktop does not run), so treat the first open as a verification step. The CSV + DAX + theme kit (Option B) works regardless. All data in `sample-data/` is sample/demo data.

## Option A — Open the Power BI Project (PBIP)

1. Install/update **Power BI Desktop**. If the PBIP option is missing: *File → Options and settings → Options → Preview features → enable “Power BI Project (.pbip) save option”*, then restart Desktop.
2. Copy this whole repository to a short local path, e.g. `C:\LogisticsAnalytics\`.
3. Open `powerbi/LogisticsAnalytics.pbip`.
4. When prompted about the data source, set the **`pDataFolder`** parameter to your sample-data folder, e.g. `C:\LogisticsAnalytics\powerbi\sample-data` (*Transform data → Manage parameters*), then **Refresh**. The semantic model loads the seven sample CSVs (`trips.csv`, `vehicles.csv`, `drivers.csv`, `routes.csv`, `clients.csv`, `fuel.csv`, `maintenance.csv`) through Power Query partitions and generates `dim_date` (2024-01-01 to 2027-12-31) in Power Query.
5. Check the 6 report pages (Executive Overview, Trips & Routes, Fleet & Vehicles, Drivers, Fuel & Maintenance, Cost & Revenue), then *File → Save As → Power BI file (.pbix)* to produce your `.pbix`.

## Option B — Build it from the kit (always works)

1. Create a Text parameter named **`pDataFolder`** (*Transform data → Manage parameters → New parameter*) pointing at your `sample-data` folder.
2. For each query in `power-query.m`: *Get data → Blank query → Advanced Editor*, paste the block, and rename the query to the table name shown (`fact_trips`, `fact_fuel`, `fact_maintenance`, `dim_vehicle`, `dim_driver`, `dim_route`, `dim_client`, `dim_date`). Each query promotes headers, applies column types, and adds a `date_key` (yyyymmdd) to the fact tables.
3. Create the star-schema relationships in Model view (many-to-one, single direction dimension → fact):
   - `fact_trips[date_key] → dim_date[date_key]`, `[vehicle_id] → dim_vehicle`, `[driver_id] → dim_driver`, `[route_id] → dim_route`, `[client_id] → dim_client`
   - `fact_fuel[date_key] → dim_date`, `[vehicle_id] → dim_vehicle`, `[driver_id] → dim_driver`
   - `fact_maintenance[date_key] → dim_date`, `[vehicle_id] → dim_vehicle`

   There is deliberately no `dim_region`: region is an attribute on `fact_trips` and on the vehicle/driver/route/client dimensions, so a shared region dimension would create ambiguous filter paths. Slice by `fact_trips[region]` for trip geography.
4. Paste the measures from `measures.dax` (*Modeling → New measure*, one at a time; 30 measures — trips, completion, on-time performance, delay, KM/empty KM, load factor, fleet utilisation/availability, drivers, fuel, maintenance, MTBF/MTTR, revenue/margin/per-KM economics, expiring documents). In the PBIP they are already defined on `fact_trips`.
5. *View → Themes → Browse for themes* → apply `theme.json` (Purple Glassmorphism). The PBIP already carries the same theme as a registered resource (`LogisticsAnalytics.Report/StaticResources/RegisteredResources/PurpleGlassmorphism.json`).
6. Build the 6 pages with KPI cards, a revenue-vs-margin trend, route/driver bars, a fleet donut, and slicers (region, route type, vehicle type, client sector) — mirroring the web dashboard tabs. In the PBIP each page already has 4 KPI cards, one main chart, one slicer and one table (7 visuals per page, 42 total).
7. *File → Save As → .pbix*.

## Measure assumptions (read before quoting numbers)

- **Flags:** `completed_flag` / `on_time_flag` are 0/1. On-Time Performance % divides by completed trips only.
- **Empty KM:** `empty_km` is assumed to be a subset of `actual_km`, so Empty KM % = empty / actual and Total KM = actual.
- **Active Vehicles / Vehicle Availability %:** count `dim_vehicle[status] = "Active"`.
- **Breakdowns / MTBF / MTTR:** a breakdown is an unplanned repair, recorded in this source as `maintenance_type = "Corrective"` (Preventive / Inspection / Tires are planned work and excluded). If your source labels breakdowns differently, change the filter value in `measures.dax`. MTBF is approximate: operating hours are proxied as Total KM ÷ 40 km/h average coach speed, since the source has no engine-hours column.
- **Gross Margin:** Total Revenue − Total Trip Cost. Fuel and maintenance spend are reported separately and are **not** subtracted again, to avoid double counting if `trip_cost_sar` already includes them. If your `trip_cost_sar` excludes fuel/maintenance, subtract `[Fuel Cost]` and `[Maintenance Cost]` in the Gross Margin measure.
- **Fuel Consumption L/100km:** fuel is recorded at fill-up, trips at travel, so use monthly-or-longer windows; short windows can mismatch.
- **Expiring Documents:** vehicles with registration, insurance **or** inspection expiring within 30 days after the latest `trip_date` in the current filter context. Already-expired documents are not counted; widen the window in the measure if you want overdue included.
- **Trips per Driver** divides by the whole driver roster (`dim_driver`), not only drivers who ran trips.

## Replace sample data with your own

Keep the same column names, overwrite the CSVs in `sample-data/` (or repoint `pDataFolder` / each query's source), and Refresh. Every measure and visual recalculates. Never commit real operational or personal data (driver names, plate codes) to a public repo.
