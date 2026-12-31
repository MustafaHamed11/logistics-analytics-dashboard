# Data Model — Logistics Analytics

Star schema designed for fast KPI slicing by date, region, vehicle, driver,
route and client. Grain: one row per trip / fueling / maintenance event.

## Fact tables
| Table | Grain | Key measures |
|---|---|---|
| `fact_trips` | 1 row per trip | planned/actual/empty km, passengers, capacity, delay minutes, on-time & completed flags, revenue, trip cost |
| `fact_fuel` | 1 row per fueling | liters, cost, odometer |
| `fact_maintenance` | 1 row per maintenance event | cost, downtime hours, type/category |

## Dimension tables
| Table | Attributes |
|---|---|
| `dim_vehicle` | plate code (fictional in sample), type, capacity, model year, region, depot, status, registration/insurance/inspection expiry, odometer |
| `dim_driver` | name (fictional in sample), region, depot, status, licence expiry, experience, rating |
| `dim_route` | route name, origin, destination, region, distance, route type |
| `dim_client` | client name (fictional in sample), sector, region |
| `dim_date` | date, year, quarter, month, month name, year-month |
| `dim_region` | 8 Saudi regions in the sample data |

## Relationships
`fact_trips` → dim_date, dim_vehicle, dim_driver, dim_route, dim_client ·
`fact_fuel` → dim_date, dim_vehicle, dim_driver ·
`fact_maintenance` → dim_date, dim_vehicle. Single-direction filtering
(dimension → fact), matching the Power BI semantic model in `powerbi/`.

## Data quality rules (ETL)
- English/Arabic header normalization, Arabic-Indic digits, currency/comma stripping
- De-duplication on business keys (trip/vehicle/driver/fuel/maintenance IDs)
- Orphan foreign keys create stub dimension rows and are reported, never dropped silently
- Unparseable dates load with NULL `date_key` and are counted in the DQ report
- On-time derived as completed AND delay ≤ 10 minutes when the flag is absent

> All bundled data is **sample data**: fictional plate codes (`PLT-0001`…),
> `Driver 001`…, `Client A`…. No real company, vehicle, driver or client data.
