// Power Query (M) — one query per table, for the kit build (Option B in README.md).
// In Power BI Desktop: create a Text parameter named pDataFolder pointing at your
// sample-data folder, then for each query below: Get data > Blank query > Advanced
// Editor, paste the block, and rename the query to the table name shown.
// The PBIP semantic model already contains equivalent partitions driven by pDataFolder.

// ===== fact_trips  (source: sample-data/trips.csv) =====
let
    Source = Csv.Document(File.Contents(pDataFolder & "\trips.csv"),
        [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Typed = Table.TransformColumnTypes(Promoted, {
        {"trip_id", type text},
        {"trip_date", type date},
        {"vehicle_id", type text},
        {"driver_id", type text},
        {"route_id", type text},
        {"client_id", type text},
        {"region", type text},
        {"planned_km", type number},
        {"actual_km", type number},
        {"empty_km", type number},
        {"passengers", Int64.Type},
        {"capacity", Int64.Type},
        {"delay_minutes", type number},
        {"on_time_flag", Int64.Type},
        {"completed_flag", Int64.Type},
        {"status", type text},
        {"revenue_sar", type number},
        {"trip_cost_sar", type number}}),
    WithKeys = Table.AddColumn(Typed, "date_key",
        each Date.Year([trip_date])*10000 + Date.Month([trip_date])*100 + Date.Day([trip_date]), Int64.Type)
in
    WithKeys

// ===== fact_fuel  (source: sample-data/fuel.csv) =====
let
    Source = Csv.Document(File.Contents(pDataFolder & "\fuel.csv"),
        [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Typed = Table.TransformColumnTypes(Promoted, {
        {"fuel_id", type text},
        {"fuel_date", type date},
        {"vehicle_id", type text},
        {"driver_id", type text},
        {"liters", type number},
        {"cost_sar", type number},
        {"odometer_km", type number}}),
    WithKeys = Table.AddColumn(Typed, "date_key",
        each Date.Year([fuel_date])*10000 + Date.Month([fuel_date])*100 + Date.Day([fuel_date]), Int64.Type)
in
    WithKeys

// ===== fact_maintenance  (source: sample-data/maintenance.csv) =====
let
    Source = Csv.Document(File.Contents(pDataFolder & "\maintenance.csv"),
        [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Typed = Table.TransformColumnTypes(Promoted, {
        {"maintenance_id", type text},
        {"maintenance_date", type date},
        {"vehicle_id", type text},
        {"maintenance_type", type text},
        {"category", type text},
        {"cost_sar", type number},
        {"downtime_hours", type number},
        {"status", type text},
        {"next_service_date", type date}}),
    WithKeys = Table.AddColumn(Typed, "date_key",
        each Date.Year([maintenance_date])*10000 + Date.Month([maintenance_date])*100 + Date.Day([maintenance_date]), Int64.Type)
in
    WithKeys

// ===== dim_vehicle  (source: sample-data/vehicles.csv) =====
let
    Source = Csv.Document(File.Contents(pDataFolder & "\vehicles.csv"),
        [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Typed = Table.TransformColumnTypes(Promoted, {
        {"vehicle_id", type text},
        {"plate_code", type text},
        {"vehicle_type", type text},
        {"capacity", Int64.Type},
        {"model_year", Int64.Type},
        {"region", type text},
        {"depot", type text},
        {"status", type text},
        {"registration_expiry", type date},
        {"insurance_expiry", type date},
        {"inspection_expiry", type date},
        {"odometer_km", type number}})
in
    Typed

// ===== dim_driver  (source: sample-data/drivers.csv) =====
let
    Source = Csv.Document(File.Contents(pDataFolder & "\drivers.csv"),
        [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Typed = Table.TransformColumnTypes(Promoted, {
        {"driver_id", type text},
        {"driver_name", type text},
        {"region", type text},
        {"depot", type text},
        {"status", type text},
        {"license_expiry", type date},
        {"experience_years", type number},
        {"rating", type number}})
in
    Typed

// ===== dim_route  (source: sample-data/routes.csv) =====
let
    Source = Csv.Document(File.Contents(pDataFolder & "\routes.csv"),
        [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Typed = Table.TransformColumnTypes(Promoted, {
        {"route_id", type text},
        {"route_name", type text},
        {"origin", type text},
        {"destination", type text},
        {"region", type text},
        {"distance_km", type number},
        {"route_type", type text}})
in
    Typed

// ===== dim_client  (source: sample-data/clients.csv) =====
let
    Source = Csv.Document(File.Contents(pDataFolder & "\clients.csv"),
        [Delimiter=",", Encoding=65001, QuoteStyle=QuoteStyle.None]),
    Promoted = Table.PromoteHeaders(Source, [PromoteAllScalars=true]),
    Typed = Table.TransformColumnTypes(Promoted, {
        {"client_id", type text},
        {"client_name", type text},
        {"sector", type text},
        {"region", type text}})
in
    Typed

// ===== dim_date  (generated calendar, 2024-01-01 to 2027-12-31) =====
let
    Start = #date(2024,1,1),
    Days = List.Dates(Start, 1461, #duration(1,0,0,0)),
    T = Table.FromList(Days, Splitter.SplitByNothing(), {"full_date"}),
    Typed = Table.TransformColumnTypes(T, {{"full_date", type date}}),
    WithCols = Table.AddColumns(Typed, {
        {"date_key", each Date.Year([full_date])*10000+Date.Month([full_date])*100+Date.Day([full_date]), Int64.Type},
        {"year", each Date.Year([full_date]), Int64.Type},
        {"quarter", each Date.QuarterOfYear([full_date]), Int64.Type},
        {"month", each Date.Month([full_date]), Int64.Type},
        {"month_name", each Date.MonthName([full_date]), type text},
        {"year_month", each Date.ToText([full_date],"yyyy-MM"), type text}})
in
    WithCols
