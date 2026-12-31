-- Logistics KPI queries (SQLite). Each query is standalone against sql/schema.sql.

-- 1) Executive KPIs: completion, OTP, load factor, empty km, margin
SELECT COUNT(*) AS total_trips,
  SUM(completed_flag) AS completed_trips,
  ROUND(100.0*SUM(completed_flag)/NULLIF(COUNT(*),0),2) AS completion_rate_pct,
  ROUND(100.0*SUM(on_time_flag)/NULLIF(SUM(completed_flag),0),2) AS otp_pct,
  ROUND(AVG(CASE WHEN completed_flag=1 THEN delay_minutes END),1) AS avg_delay_min,
  ROUND(SUM(actual_km),0) AS total_km,
  ROUND(100.0*SUM(empty_km)/NULLIF(SUM(actual_km),0),2) AS empty_km_pct,
  ROUND(100.0*SUM(passengers)/NULLIF(SUM(capacity),0),2) AS load_factor_pct,
  ROUND(SUM(revenue_sar),0) AS revenue_sar, ROUND(SUM(trip_cost_sar),0) AS trip_cost_sar,
  ROUND(SUM(revenue_sar)-SUM(trip_cost_sar),0) AS gross_margin_sar,
  ROUND(100.0*(SUM(revenue_sar)-SUM(trip_cost_sar))/NULLIF(SUM(revenue_sar),0),2) AS margin_pct,
  ROUND(SUM(trip_cost_sar)/NULLIF(SUM(actual_km),0),3) AS cost_per_km,
  ROUND(SUM(revenue_sar)/NULLIF(SUM(actual_km),0),3) AS revenue_per_km
FROM fact_trips;

-- 2) Monthly trend: trips, OTP, revenue, margin
SELECT d.year_month, COUNT(*) trips,
  ROUND(100.0*SUM(t.on_time_flag)/NULLIF(SUM(t.completed_flag),0),1) otp_pct,
  ROUND(SUM(t.revenue_sar),0) revenue_sar,
  ROUND(SUM(t.revenue_sar)-SUM(t.trip_cost_sar),0) margin_sar
FROM fact_trips t JOIN dim_date d ON d.date_key=t.date_key
GROUP BY d.year_month ORDER BY d.year_month;

-- 3) Route performance ranking (window function)
SELECT r.route_name, r.region, COUNT(*) trips,
  ROUND(100.0*SUM(t.on_time_flag)/NULLIF(SUM(t.completed_flag),0),1) otp_pct,
  ROUND(SUM(t.trip_cost_sar)/NULLIF(SUM(t.actual_km),0),2) cost_per_km,
  ROUND(SUM(t.revenue_sar)-SUM(t.trip_cost_sar),0) margin_sar,
  RANK() OVER (ORDER BY SUM(t.revenue_sar)-SUM(t.trip_cost_sar) DESC) AS margin_rank
FROM fact_trips t JOIN dim_route r ON r.route_id=t.route_id
GROUP BY r.route_id ORDER BY margin_rank LIMIT 15;

-- 4) Driver ranking: OTP, delay, trips, rating (window functions)
SELECT dr.driver_id, dr.driver_name, dr.region, COUNT(*) trips,
  ROUND(100.0*SUM(t.on_time_flag)/NULLIF(SUM(t.completed_flag),0),1) otp_pct,
  ROUND(AVG(t.delay_minutes),1) avg_delay_min, dr.rating,
  RANK() OVER (PARTITION BY dr.region ORDER BY SUM(t.on_time_flag)*1.0/NULLIF(SUM(t.completed_flag),0) DESC) AS otp_rank_in_region
FROM fact_trips t JOIN dim_driver dr ON dr.driver_id=t.driver_id
GROUP BY dr.driver_id ORDER BY otp_pct DESC LIMIT 20;

-- 5) Fleet utilization & availability
SELECT (SELECT COUNT(*) FROM dim_vehicle) AS total_vehicles,
  (SELECT COUNT(*) FROM dim_vehicle WHERE status='Active') AS active_vehicles,
  ROUND(100.0*(SELECT COUNT(*) FROM dim_vehicle WHERE status='Active')
        /(SELECT COUNT(*) FROM dim_vehicle),1) AS availability_pct,
  (SELECT COUNT(DISTINCT vehicle_id) FROM fact_trips) AS vehicles_used,
  ROUND(100.0*(SELECT COUNT(DISTINCT vehicle_id) FROM fact_trips)
        /(SELECT COUNT(*) FROM dim_vehicle WHERE status='Active'),1) AS utilization_pct;

-- 6) Fuel consumption L/100km by vehicle type
SELECT v.vehicle_type, ROUND(SUM(f.liters),0) liters, ROUND(SUM(f.cost_sar),0) fuel_cost_sar,
  ROUND(100.0*SUM(f.liters)/NULLIF((SELECT SUM(t.actual_km) FROM fact_trips t
    JOIN dim_vehicle v2 ON v2.vehicle_id=t.vehicle_id WHERE v2.vehicle_type=v.vehicle_type),0),2) AS liters_per_100km
FROM fact_fuel f JOIN dim_vehicle v ON v.vehicle_id=f.vehicle_id
GROUP BY v.vehicle_type ORDER BY liters_per_100km DESC;

-- 7) Maintenance: cost, breakdowns, MTTR, downtime by category
SELECT category, COUNT(*) events, ROUND(SUM(cost_sar),0) cost_sar,
  ROUND(SUM(downtime_hours),1) downtime_h,
  ROUND(AVG(downtime_hours),1) mttr_h
FROM fact_maintenance GROUP BY category ORDER BY cost_sar DESC;

-- 8) Document expiry alerts (next 30 days from latest trip date)
SELECT vehicle_id, plate_code, vehicle_type, region,
  registration_expiry, insurance_expiry, inspection_expiry
FROM dim_vehicle
WHERE MIN(registration_expiry, insurance_expiry, inspection_expiry)
      <= date((SELECT MAX(full_date) FROM dim_date), '+30 days')
ORDER BY MIN(registration_expiry, insurance_expiry, inspection_expiry) LIMIT 50;

-- 9) Client profitability
SELECT c.client_name, c.sector, COUNT(*) trips,
  ROUND(SUM(t.revenue_sar),0) revenue_sar,
  ROUND(100.0*(SUM(t.revenue_sar)-SUM(t.trip_cost_sar))/NULLIF(SUM(t.revenue_sar),0),1) margin_pct
FROM fact_trips t JOIN dim_client c ON c.client_id=t.client_id
GROUP BY c.client_id ORDER BY revenue_sar DESC;

-- 10) Region summary
SELECT region, COUNT(*) trips, ROUND(SUM(actual_km),0) km,
  ROUND(100.0*SUM(on_time_flag)/NULLIF(SUM(completed_flag),0),1) otp_pct,
  ROUND(SUM(revenue_sar)-SUM(trip_cost_sar),0) margin_sar
FROM fact_trips GROUP BY region ORDER BY margin_sar DESC;
