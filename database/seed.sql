-- =============================================================================
-- SPARK WATCH — Realistic Sample Seed Data (seed.sql)
-- Competition: DEV OR DIE (Web Development Track) | Team: CtrlC Warriors
-- Owner: Akhil Kumar (20264010) — Team Leader & Database/Data Logic Lead
-- Usage:
--   psql -d spark_watch -f database/schema.sql
--   psql -d spark_watch -f database/seed.sql
-- Notes:
--   * Idempotent reset: TRUNCATEs all tables and resets sequences cleanly.
--   * Generates 30 days (2026-11-02 to 2026-12-01) of daily meter readings
--     across 15 meters (450 rows), including realistic waste spikes for
--     Chart.js dashboards and threshold alert demos.
--   * Replace placeholder password_hash strings via Rishabh's bcrypt script
--     before production login testing.
-- =============================================================================

BEGIN;

TRUNCATE TABLE
    alerts,
    targets,
    thresholds,
    readings,
    users,
    meters,
    units,
    floors,
    buildings
RESTART IDENTITY CASCADE;

-- =============================================================================
-- 1. BUILDINGS (2 Campus/Residential Blocks)
-- =============================================================================

INSERT INTO buildings (name, code, block_or_address, is_active) VALUES
    ('Swami Vivekananda Hostel (Block A)', 'HOSTEL-A', 'North Campus Hostel Wing, MNNIT Allahabad', TRUE),
    ('Faculty Residency Apartments (Block B)', 'RES-B', 'South Residential Enclave, MNNIT Allahabad', TRUE);

-- =============================================================================
-- 2. FLOORS (2 Floors per Building)
-- =============================================================================

INSERT INTO floors (building_id, floor_number, label, is_active) VALUES
    ((SELECT id FROM buildings WHERE code = 'HOSTEL-A'), 1, 'First Floor', TRUE),
    ((SELECT id FROM buildings WHERE code = 'HOSTEL-A'), 2, 'Second Floor', TRUE),
    ((SELECT id FROM buildings WHERE code = 'RES-B'),    1, 'First Floor', TRUE),
    ((SELECT id FROM buildings WHERE code = 'RES-B'),    2, 'Second Floor', TRUE);

-- =============================================================================
-- 3. UNITS (8 Units: Hostel Rooms, Common Corridor & Residential Flats)
-- =============================================================================

INSERT INTO units (floor_id, unit_number, unit_type, occupant_count, is_active) VALUES
    -- HOSTEL-A, Floor 1
    ((SELECT f.id FROM floors f JOIN buildings b ON b.id = f.building_id WHERE b.code = 'HOSTEL-A' AND f.floor_number = 1), 'A-101', 'ROOM',   2, TRUE),
    ((SELECT f.id FROM floors f JOIN buildings b ON b.id = f.building_id WHERE b.code = 'HOSTEL-A' AND f.floor_number = 1), 'A-102', 'ROOM',   2, TRUE),
    ((SELECT f.id FROM floors f JOIN buildings b ON b.id = f.building_id WHERE b.code = 'HOSTEL-A' AND f.floor_number = 1), 'A-100', 'COMMON', 0, TRUE),
    -- HOSTEL-A, Floor 2
    ((SELECT f.id FROM floors f JOIN buildings b ON b.id = f.building_id WHERE b.code = 'HOSTEL-A' AND f.floor_number = 2), 'A-201', 'ROOM',   2, TRUE),
    ((SELECT f.id FROM floors f JOIN buildings b ON b.id = f.building_id WHERE b.code = 'HOSTEL-A' AND f.floor_number = 2), 'A-202', 'ROOM',   2, TRUE),
    -- RES-B, Floor 1
    ((SELECT f.id FROM floors f JOIN buildings b ON b.id = f.building_id WHERE b.code = 'RES-B'    AND f.floor_number = 1), 'B-101', 'FLAT',   4, TRUE),
    ((SELECT f.id FROM floors f JOIN buildings b ON b.id = f.building_id WHERE b.code = 'RES-B'    AND f.floor_number = 1), 'B-102', 'FLAT',   3, TRUE),
    -- RES-B, Floor 2
    ((SELECT f.id FROM floors f JOIN buildings b ON b.id = f.building_id WHERE b.code = 'RES-B'    AND f.floor_number = 2), 'B-201', 'FLAT',   4, TRUE);

-- =============================================================================
-- 4. METERS (15 Meters: Electricity in kWh, Water in L)
-- =============================================================================

INSERT INTO meters (unit_id, meter_code, utility_type, unit_of_measure, is_active) VALUES
    -- HOSTEL-A meters
    ((SELECT id FROM units WHERE unit_number = 'A-101'), 'ELEC-A101', 'ELECTRICITY', 'kWh', TRUE),
    ((SELECT id FROM units WHERE unit_number = 'A-101'), 'WATR-A101', 'WATER',       'L',   TRUE),
    ((SELECT id FROM units WHERE unit_number = 'A-102'), 'ELEC-A102', 'ELECTRICITY', 'kWh', TRUE),
    ((SELECT id FROM units WHERE unit_number = 'A-102'), 'WATR-A102', 'WATER',       'L',   TRUE),
    ((SELECT id FROM units WHERE unit_number = 'A-100'), 'ELEC-A100', 'ELECTRICITY', 'kWh', TRUE),
    ((SELECT id FROM units WHERE unit_number = 'A-201'), 'ELEC-A201', 'ELECTRICITY', 'kWh', TRUE),
    ((SELECT id FROM units WHERE unit_number = 'A-201'), 'WATR-A201', 'WATER',       'L',   TRUE),
    ((SELECT id FROM units WHERE unit_number = 'A-202'), 'ELEC-A202', 'ELECTRICITY', 'kWh', TRUE),
    ((SELECT id FROM units WHERE unit_number = 'A-202'), 'WATR-A202', 'WATER',       'L',   TRUE),
    -- RES-B meters
    ((SELECT id FROM units WHERE unit_number = 'B-101'), 'ELEC-B101', 'ELECTRICITY', 'kWh', TRUE),
    ((SELECT id FROM units WHERE unit_number = 'B-101'), 'WATR-B101', 'WATER',       'L',   TRUE),
    ((SELECT id FROM units WHERE unit_number = 'B-102'), 'ELEC-B102', 'ELECTRICITY', 'kWh', TRUE),
    ((SELECT id FROM units WHERE unit_number = 'B-102'), 'WATR-B102', 'WATER',       'L',   TRUE),
    ((SELECT id FROM units WHERE unit_number = 'B-201'), 'ELEC-B201', 'ELECTRICITY', 'kWh', TRUE),
    ((SELECT id FROM units WHERE unit_number = 'B-201'), 'WATR-B201', 'WATER',       'L',   TRUE);

-- =============================================================================
-- 5. DEMO USERS (1 Admin, 2 Facility Managers, 2 Residents)
-- =============================================================================
-- NOTE: Replace password_hash values with real bcrypt hashes generated by the
-- backend auth service for local/demo login (e.g., Password123!).

INSERT INTO users (full_name, email, password_hash, role, unit_id, building_id, is_active) VALUES
    (
        'Akhil Kumar',
        'admin@sparkwatch.local',
        '$2b$10$demoPlaceholderHashAdmin000000000000000000000000000001',
        'ADMIN',
        NULL,
        NULL,
        TRUE
    ),
    (
        'Rishabh Yadav',
        'manager.hostel@sparkwatch.local',
        '$2b$10$demoPlaceholderHashManager0000000000000000000000000002',
        'FACILITY_MANAGER',
        NULL,
        (SELECT id FROM buildings WHERE code = 'HOSTEL-A'),
        TRUE
    ),
    (
        'Madhav Yadav',
        'manager.res@sparkwatch.local',
        '$2b$10$demoPlaceholderHashManager0000000000000000000000000003',
        'FACILITY_MANAGER',
        NULL,
        (SELECT id FROM buildings WHERE code = 'RES-B'),
        TRUE
    ),
    (
        'Annanta Teotia',
        'resident.a101@sparkwatch.local',
        '$2b$10$demoPlaceholderHashResident000000000000000000000000004',
        'RESIDENT',
        (SELECT id FROM units WHERE unit_number = 'A-101'),
        (SELECT id FROM buildings WHERE code = 'HOSTEL-A'),
        TRUE
    ),
    (
        'Priya Sharma',
        'resident.b101@sparkwatch.local',
        '$2b$10$demoPlaceholderHashResident000000000000000000000000005',
        'RESIDENT',
        (SELECT id FROM units WHERE unit_number = 'B-101'),
        (SELECT id FROM buildings WHERE code = 'RES-B'),
        TRUE
    );

-- =============================================================================
-- 6. METER READINGS (30 Days: 2026-11-02 to 2026-12-01 | 450 Rows)
-- =============================================================================
-- Generates deterministic daily interval readings across all 15 meters with:
--   * Higher weekday/evening demand & realistic room vs. flat baselines
--   * Mixed sources (CSV for historical import, MANUAL & SIMULATOR for recent)
--   * Intentional waste spikes on recent dates to trigger demo alerts

INSERT INTO readings (meter_id, consumption_value, recorded_at, source, recorded_by)
SELECT
    m.id AS meter_id,
    ROUND(
        (
            CASE
                -- Deliberate waste anomaly #1: Hostel corridor lights left on overnight (Nov 30 & Dec 1)
                WHEN m.meter_code = 'ELEC-A100' AND d.day_idx IN (28, 29) THEN 34.800
                -- Deliberate waste anomaly #2: Suspected leaking pipe in Room A-102 (Nov 29 - Dec 1)
                WHEN m.meter_code = 'WATR-A102' AND d.day_idx IN (27, 28, 29) THEN 785.000
                -- Deliberate waste anomaly #3: AC/heater left running in Flat B-101 (Nov 28)
                WHEN m.meter_code = 'ELEC-B101' AND d.day_idx = 26 THEN 29.400
                -- Normal daily baselines with realistic variation
                WHEN m.utility_type = 'ELECTRICITY' AND u.unit_type = 'ROOM' THEN
                    5.2 + ((m.id * 3 + d.day_idx * 7) % 10) * 0.35
                WHEN m.utility_type = 'ELECTRICITY' AND u.unit_type = 'COMMON' THEN
                    11.5 + ((d.day_idx * 5) % 8) * 0.45
                WHEN m.utility_type = 'ELECTRICITY' AND u.unit_type = 'FLAT' THEN
                    12.8 + ((m.id * 5 + d.day_idx * 11) % 12) * 0.55
                WHEN m.utility_type = 'WATER' AND u.unit_type = 'ROOM' THEN
                    210.0 + ((m.id * 7 + d.day_idx * 13) % 15) * 8.5
                ELSE
                    430.0 + ((m.id * 9 + d.day_idx * 17) % 18) * 12.0
            END
        )::NUMERIC,
        3
    ) AS consumption_value,
    (TIMESTAMPTZ '2026-11-02 18:00:00+00' + (d.day_idx || ' days')::INTERVAL) AS recorded_at,
    CASE
        WHEN d.day_idx < 24 THEN 'CSV'::reading_source
        WHEN d.day_idx < 28 THEN 'MANUAL'::reading_source
        ELSE 'SIMULATOR'::reading_source
    END AS source,
    (
        SELECT id FROM users
        WHERE email = CASE
            WHEN b.code = 'HOSTEL-A' THEN 'manager.hostel@sparkwatch.local'
            ELSE 'manager.res@sparkwatch.local'
        END
    ) AS recorded_by
FROM meters m
JOIN units u     ON u.id = m.unit_id
JOIN floors f    ON f.id = u.floor_id
JOIN buildings b ON b.id = f.building_id
CROSS JOIN generate_series(0, 29) AS d(day_idx);

-- =============================================================================
-- 7. THRESHOLDS (6 Active Rules across Unit, Building & Community Scopes)
-- =============================================================================

INSERT INTO thresholds (scope_type, scope_id, utility_type, period, max_limit, is_active, created_by) VALUES
    -- Unit-level daily electricity threshold for Corridor A-100
    (
        'UNIT',
        (SELECT id FROM units WHERE unit_number = 'A-100'),
        'ELECTRICITY',
        'DAILY',
        18.000,
        TRUE,
        (SELECT id FROM users WHERE email = 'admin@sparkwatch.local')
    ),
    -- Unit-level daily water threshold for Room A-102
    (
        'UNIT',
        (SELECT id FROM units WHERE unit_number = 'A-102'),
        'WATER',
        'DAILY',
        400.000,
        TRUE,
        (SELECT id FROM users WHERE email = 'admin@sparkwatch.local')
    ),
    -- Unit-level daily electricity threshold for Flat B-101
    (
        'UNIT',
        (SELECT id FROM units WHERE unit_number = 'B-101'),
        'ELECTRICITY',
        'DAILY',
        22.000,
        TRUE,
        (SELECT id FROM users WHERE email = 'admin@sparkwatch.local')
    ),
    -- Building-level weekly electricity threshold for HOSTEL-A
    (
        'BUILDING',
        (SELECT id FROM buildings WHERE code = 'HOSTEL-A'),
        'ELECTRICITY',
        'WEEKLY',
        320.000,
        TRUE,
        (SELECT id FROM users WHERE email = 'admin@sparkwatch.local')
    ),
    -- Building-level monthly water threshold for HOSTEL-A
    (
        'BUILDING',
        (SELECT id FROM buildings WHERE code = 'HOSTEL-A'),
        'WATER',
        'MONTHLY',
        36000.000,
        TRUE,
        (SELECT id FROM users WHERE email = 'admin@sparkwatch.local')
    ),
    -- Community-wide monthly electricity threshold (scope_id MUST be NULL)
    (
        'COMMUNITY',
        NULL,
        'ELECTRICITY',
        'MONTHLY',
        3000.000,
        TRUE,
        (SELECT id FROM users WHERE email = 'admin@sparkwatch.local')
    );

-- =============================================================================
-- 8. ALERTS (2 OPEN Active Alerts + 2 RESOLVED Historical Alerts)
-- =============================================================================

INSERT INTO alerts (
    threshold_id, scope_type, scope_id, utility_type,
    observed_value, limit_value, status, triggered_at, resolved_at, resolved_by
) VALUES
    -- OPEN Alert #1: Corridor lights left on overnight in A-100
    (
        (SELECT id FROM thresholds WHERE scope_type = 'UNIT' AND scope_id = (SELECT id FROM units WHERE unit_number = 'A-100') AND utility_type = 'ELECTRICITY'),
        'UNIT',
        (SELECT id FROM units WHERE unit_number = 'A-100'),
        'ELECTRICITY',
        34.800,
        18.000,
        'OPEN',
        TIMESTAMPTZ '2026-12-01 18:05:00+00',
        NULL,
        NULL
    ),
    -- OPEN Alert #2: Suspected leaking water pipe in Room A-102
    (
        (SELECT id FROM thresholds WHERE scope_type = 'UNIT' AND scope_id = (SELECT id FROM units WHERE unit_number = 'A-102') AND utility_type = 'WATER'),
        'UNIT',
        (SELECT id FROM units WHERE unit_number = 'A-102'),
        'WATER',
        785.000,
        400.000,
        'OPEN',
        TIMESTAMPTZ '2026-12-01 18:05:00+00',
        NULL,
        NULL
    ),
    -- RESOLVED Alert #3: Prior corridor spike acknowledged & fixed by Hostel Manager
    (
        (SELECT id FROM thresholds WHERE scope_type = 'UNIT' AND scope_id = (SELECT id FROM units WHERE unit_number = 'A-100') AND utility_type = 'ELECTRICITY'),
        'UNIT',
        (SELECT id FROM units WHERE unit_number = 'A-100'),
        'ELECTRICITY',
        34.800,
        18.000,
        'RESOLVED',
        TIMESTAMPTZ '2026-11-30 18:05:00+00',
        TIMESTAMPTZ '2026-12-01 07:30:00+00',
        (SELECT id FROM users WHERE email = 'manager.hostel@sparkwatch.local')
    ),
    -- RESOLVED Alert #4: Flat B-101 AC spike resolved by Residency Manager
    (
        (SELECT id FROM thresholds WHERE scope_type = 'UNIT' AND scope_id = (SELECT id FROM units WHERE unit_number = 'B-101') AND utility_type = 'ELECTRICITY'),
        'UNIT',
        (SELECT id FROM units WHERE unit_number = 'B-101'),
        'ELECTRICITY',
        29.400,
        22.000,
        'RESOLVED',
        TIMESTAMPTZ '2026-11-28 18:10:00+00',
        TIMESTAMPTZ '2026-11-29 09:15:00+00',
        (SELECT id FROM users WHERE email = 'manager.res@sparkwatch.local')
    );

-- =============================================================================
-- 9. SAVING TARGETS (4 Active Goals for Progress Trackers & Reports)
-- =============================================================================

INSERT INTO targets (
    scope_type, scope_id, utility_type,
    baseline_value, target_value, start_date, end_date, is_active, created_by
) VALUES
    -- HOSTEL-A electricity reduction target (15% saving)
    (
        'BUILDING',
        (SELECT id FROM buildings WHERE code = 'HOSTEL-A'),
        'ELECTRICITY',
        1400.000,
        1190.000,
        DATE '2026-11-01',
        DATE '2026-12-31',
        TRUE,
        (SELECT id FROM users WHERE email = 'admin@sparkwatch.local')
    ),
    -- HOSTEL-A water reduction target (12% saving)
    (
        'BUILDING',
        (SELECT id FROM buildings WHERE code = 'HOSTEL-A'),
        'WATER',
        38000.000,
        33440.000,
        DATE '2026-11-01',
        DATE '2026-12-31',
        TRUE,
        (SELECT id FROM users WHERE email = 'admin@sparkwatch.local')
    ),
    -- RES-B electricity reduction target (10% saving)
    (
        'BUILDING',
        (SELECT id FROM buildings WHERE code = 'RES-B'),
        'ELECTRICITY',
        1650.000,
        1485.000,
        DATE '2026-11-01',
        DATE '2026-12-31',
        TRUE,
        (SELECT id FROM users WHERE email = 'admin@sparkwatch.local')
    ),
    -- Community-wide electricity reduction target (scope_id MUST be NULL)
    (
        'COMMUNITY',
        NULL,
        'ELECTRICITY',
        3050.000,
        2650.000,
        DATE '2026-11-01',
        DATE '2026-12-31',
        TRUE,
        (SELECT id FROM users WHERE email = 'admin@sparkwatch.local')
    );

COMMIT;