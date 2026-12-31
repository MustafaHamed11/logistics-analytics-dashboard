-- Logistics Analytics star schema (SQLite dialect; portable to SQL Server/PostgreSQL)
-- Facts: trips, fuel, maintenance. Dimensions: vehicle, driver, route, client, date, region.
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS dim_date (
  date_key INTEGER PRIMARY KEY, full_date TEXT, year INTEGER, quarter INTEGER,
  month INTEGER, month_name TEXT, year_month TEXT
);
CREATE TABLE IF NOT EXISTS dim_region (
  region_key INTEGER PRIMARY KEY, region_name TEXT UNIQUE
);
CREATE TABLE IF NOT EXISTS dim_vehicle (
  vehicle_id TEXT PRIMARY KEY, plate_code TEXT, vehicle_type TEXT, capacity INTEGER,
  model_year INTEGER, region TEXT, depot TEXT, status TEXT,
  registration_expiry TEXT, insurance_expiry TEXT, inspection_expiry TEXT, odometer_km REAL
);
CREATE TABLE IF NOT EXISTS dim_driver (
  driver_id TEXT PRIMARY KEY, driver_name TEXT, region TEXT, depot TEXT, status TEXT,
  license_expiry TEXT, experience_years INTEGER, rating REAL
);
CREATE TABLE IF NOT EXISTS dim_route (
  route_id TEXT PRIMARY KEY, route_name TEXT, origin TEXT, destination TEXT,
  region TEXT, distance_km REAL, route_type TEXT
);
CREATE TABLE IF NOT EXISTS dim_client (
  client_id TEXT PRIMARY KEY, client_name TEXT, sector TEXT, region TEXT
);
CREATE TABLE IF NOT EXISTS fact_trips (
  trip_id TEXT PRIMARY KEY, date_key INTEGER REFERENCES dim_date(date_key),
  vehicle_id TEXT REFERENCES dim_vehicle(vehicle_id),
  driver_id TEXT REFERENCES dim_driver(driver_id),
  route_id TEXT REFERENCES dim_route(route_id),
  client_id TEXT REFERENCES dim_client(client_id),
  region TEXT, planned_km REAL, actual_km REAL, empty_km REAL,
  passengers INTEGER, capacity INTEGER, delay_minutes INTEGER,
  on_time_flag INTEGER, completed_flag INTEGER, status TEXT,
  revenue_sar REAL, trip_cost_sar REAL
);
CREATE TABLE IF NOT EXISTS fact_fuel (
  fuel_id TEXT PRIMARY KEY, date_key INTEGER REFERENCES dim_date(date_key),
  vehicle_id TEXT REFERENCES dim_vehicle(vehicle_id),
  driver_id TEXT REFERENCES dim_driver(driver_id),
  liters REAL, cost_sar REAL, odometer_km REAL
);
CREATE TABLE IF NOT EXISTS fact_maintenance (
  maintenance_id TEXT PRIMARY KEY, date_key INTEGER REFERENCES dim_date(date_key),
  vehicle_id TEXT REFERENCES dim_vehicle(vehicle_id),
  maintenance_type TEXT, category TEXT, cost_sar REAL, downtime_hours REAL,
  status TEXT, next_service_date TEXT
);
CREATE INDEX IF NOT EXISTS idx_trips_date ON fact_trips(date_key);
CREATE INDEX IF NOT EXISTS idx_trips_vehicle ON fact_trips(vehicle_id);
CREATE INDEX IF NOT EXISTS idx_trips_driver ON fact_trips(driver_id);
CREATE INDEX IF NOT EXISTS idx_fuel_vehicle ON fact_fuel(vehicle_id);
CREATE INDEX IF NOT EXISTS idx_maint_vehicle ON fact_maintenance(vehicle_id);
