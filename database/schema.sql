-- =============================================================================
-- SPARK WATCH — PostgreSQL Database Schema (schema.sql)
-- Competition: DEV OR DIE (Web Development Track) | Team: CtrlC Warriors
-- Owner: Akhil Kumar (20264010) — Team Leader & Database/Data Logic Lead
-- Conventions:
--   * Tables: plural snake_case
--   * Columns: singular snake_case (1:1 parity with API JSON & CSV headers)
--   * Constraints & Indexes: pk_, fk_, uq_, chk_, idx_
--   * Enums: UPPER_SNAKE_CASE
--   * Timestamps: TIMESTAMPTZ in UTC (*_at) | Calendar dates: DATE (*_date)
--   * Hierarchy deletes: Soft deletes via is_active (ON DELETE RESTRICT on FKs)
-- =============================================================================

BEGIN;

-- =============================================================================
-- 1. CANONICAL ENUM TYPES
-- =============================================================================

CREATE TYPE user_role AS ENUM (
    'RESIDENT',
    'FACILITY_MANAGER',
    'ADMIN'
);

CREATE TYPE utility_type AS ENUM (
    'ELECTRICITY',
    'WATER'
);

CREATE TYPE reading_source AS ENUM (
    'MANUAL',
    'CSV',
    'SIMULATOR'
);

CREATE TYPE scope_type AS ENUM (
    'UNIT',
    'BUILDING',
    'COMMUNITY'
);

CREATE TYPE period_type AS ENUM (
    'DAILY',
    'WEEKLY',
    'MONTHLY'
);

CREATE TYPE alert_status AS ENUM (
    'OPEN',
    'RESOLVED'
);

-- =============================================================================
-- 2. UTILITY TRIGGER FUNCTION FOR AUTOMATIC updated_at TIMESTAMPS
-- =============================================================================

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- =============================================================================
-- 3. COMMUNITY HIERARCHY TABLES (buildings -> floors -> units -> meters)
-- =============================================================================

CREATE TABLE buildings (
    id                  BIGSERIAL       NOT NULL,
    name                VARCHAR(120)    NOT NULL,
    code                VARCHAR(32)     NOT NULL,
    block_or_address    VARCHAR(255),
    is_active           BOOLEAN         NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),

    CONSTRAINT pk_buildings PRIMARY KEY (id),
    CONSTRAINT uq_buildings_code UNIQUE (code)
);

CREATE TABLE floors (
    id                  BIGSERIAL       NOT NULL,
    building_id         BIGINT          NOT NULL,
    floor_number        INTEGER         NOT NULL,
    label               VARCHAR(64)     NOT NULL,
    is_active           BOOLEAN         NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),

    CONSTRAINT pk_floors PRIMARY KEY (id),
    CONSTRAINT fk_floors_buildings FOREIGN KEY (building_id)
        REFERENCES buildings (id) ON DELETE RESTRICT,
    CONSTRAINT uq_floors_building_number UNIQUE (building_id, floor_number)
);

CREATE TABLE units (
    id                  BIGSERIAL       NOT NULL,
    floor_id            BIGINT          NOT NULL,
    unit_number         VARCHAR(32)     NOT NULL,
    unit_type           VARCHAR(32)     NOT NULL DEFAULT 'ROOM',
    occupant_count      INTEGER         NOT NULL DEFAULT 1,
    is_active           BOOLEAN         NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),

    CONSTRAINT pk_units PRIMARY KEY (id),
    CONSTRAINT fk_units_floors FOREIGN KEY (floor_id)
        REFERENCES floors (id) ON DELETE RESTRICT,
    CONSTRAINT uq_units_floor_number UNIQUE (floor_id, unit_number),
    CONSTRAINT chk_units_occupant_count CHECK (occupant_count >= 0),
    CONSTRAINT chk_units_unit_type CHECK (
        unit_type IN ('ROOM', 'FLAT', 'COMMON', 'LAB', 'OFFICE')
    )
);

CREATE TABLE meters (
    id                  BIGSERIAL       NOT NULL,
    unit_id             BIGINT          NOT NULL,
    meter_code          VARCHAR(48)     NOT NULL,
    utility_type        utility_type    NOT NULL,
    unit_of_measure     VARCHAR(16)     NOT NULL,
    is_active           BOOLEAN         NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),

    CONSTRAINT pk_meters PRIMARY KEY (id),
    CONSTRAINT fk_meters_units FOREIGN KEY (unit_id)
        REFERENCES units (id) ON DELETE RESTRICT,
    CONSTRAINT uq_meters_meter_code UNIQUE (meter_code),
    CONSTRAINT chk_meters_utility_uom CHECK (
        (utility_type = 'ELECTRICITY' AND unit_of_measure = 'kWh') OR
        (utility_type = 'WATER' AND unit_of_measure = 'L')
    )
);

-- =============================================================================
-- 4. USERS & ROLE-BASED ACCESS CONTROL
-- =============================================================================

CREATE TABLE users (
    id                  BIGSERIAL       NOT NULL,
    full_name           VARCHAR(120)    NOT NULL,
    email               VARCHAR(160)    NOT NULL,
    password_hash       TEXT            NOT NULL,
    role                user_role       NOT NULL DEFAULT 'RESIDENT',
    unit_id             BIGINT,
    building_id         BIGINT,
    is_active           BOOLEAN         NOT NULL DEFAULT TRUE,
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),

    CONSTRAINT pk_users PRIMARY KEY (id),
    CONSTRAINT uq_users_email UNIQUE (email),
    CONSTRAINT fk_users_units FOREIGN KEY (unit_id)
        REFERENCES units (id) ON DELETE SET NULL,
    CONSTRAINT fk_users_buildings FOREIGN KEY (building_id)
        REFERENCES buildings (id) ON DELETE SET NULL
);

-- =============================================================================
-- 5. METER READINGS (INTERVAL DELTA CONSUMPTION)
-- =============================================================================

CREATE TABLE readings (
    id                  BIGSERIAL       NOT NULL,
    meter_id            BIGINT          NOT NULL,
    consumption_value   NUMERIC(12, 3)  NOT NULL,
    recorded_at         TIMESTAMPTZ     NOT NULL,
    source              reading_source  NOT NULL DEFAULT 'MANUAL',
    recorded_by         BIGINT,
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),

    CONSTRAINT pk_readings PRIMARY KEY (id),
    CONSTRAINT fk_readings_meters FOREIGN KEY (meter_id)
        REFERENCES meters (id) ON DELETE RESTRICT,
    CONSTRAINT fk_readings_users FOREIGN KEY (recorded_by)
        REFERENCES users (id) ON DELETE SET NULL,
    CONSTRAINT uq_readings_meter_recorded UNIQUE (meter_id, recorded_at),
    CONSTRAINT chk_readings_non_negative CHECK (consumption_value >= 0)
);

-- =============================================================================
-- 6. THRESHOLDS, ALERTS & SAVING TARGETS
-- =============================================================================

CREATE TABLE thresholds (
    id                  BIGSERIAL       NOT NULL,
    scope_type          scope_type      NOT NULL,
    scope_id            BIGINT,
    utility_type        utility_type    NOT NULL,
    period              period_type     NOT NULL,
    max_limit           NUMERIC(12, 3)  NOT NULL,
    is_active           BOOLEAN         NOT NULL DEFAULT TRUE,
    created_by          BIGINT,
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),

    CONSTRAINT pk_thresholds PRIMARY KEY (id),
    CONSTRAINT fk_thresholds_users FOREIGN KEY (created_by)
        REFERENCES users (id) ON DELETE SET NULL,
    CONSTRAINT chk_thresholds_max_limit_positive CHECK (max_limit > 0),
    CONSTRAINT chk_thresholds_scope_id CHECK (
        (scope_type = 'COMMUNITY' AND scope_id IS NULL) OR
        (scope_type IN ('UNIT', 'BUILDING') AND scope_id IS NOT NULL)
    )
);

CREATE TABLE alerts (
    id                  BIGSERIAL       NOT NULL,
    threshold_id        BIGINT          NOT NULL,
    scope_type          scope_type      NOT NULL,
    scope_id            BIGINT,
    utility_type        utility_type    NOT NULL,
    observed_value      NUMERIC(12, 3)  NOT NULL,
    limit_value         NUMERIC(12, 3)  NOT NULL,
    status              alert_status    NOT NULL DEFAULT 'OPEN',
    triggered_at        TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    resolved_at         TIMESTAMPTZ,
    resolved_by         BIGINT,

    CONSTRAINT pk_alerts PRIMARY KEY (id),
    CONSTRAINT fk_alerts_thresholds FOREIGN KEY (threshold_id)
        REFERENCES thresholds (id) ON DELETE RESTRICT,
    CONSTRAINT fk_alerts_users FOREIGN KEY (resolved_by)
        REFERENCES users (id) ON DELETE SET NULL,
    CONSTRAINT chk_alerts_values_non_negative CHECK (
        observed_value >= 0 AND limit_value > 0
    ),
    CONSTRAINT chk_alerts_resolved_consistency CHECK (
        (status = 'OPEN' AND resolved_at IS NULL) OR
        (status = 'RESOLVED' AND resolved_at IS NOT NULL)
    )
);

CREATE TABLE targets (
    id                  BIGSERIAL       NOT NULL,
    scope_type          scope_type      NOT NULL,
    scope_id            BIGINT,
    utility_type        utility_type    NOT NULL,
    baseline_value      NUMERIC(12, 3)  NOT NULL,
    target_value        NUMERIC(12, 3)  NOT NULL,
    start_date          DATE            NOT NULL,
    end_date            DATE            NOT NULL,
    is_active           BOOLEAN         NOT NULL DEFAULT TRUE,
    created_by          BIGINT,
    created_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),
    updated_at          TIMESTAMPTZ     NOT NULL DEFAULT NOW(),

    CONSTRAINT pk_targets PRIMARY KEY (id),
    CONSTRAINT fk_targets_users FOREIGN KEY (created_by)
        REFERENCES users (id) ON DELETE SET NULL,
    CONSTRAINT chk_targets_date_range CHECK (end_date > start_date),
    CONSTRAINT chk_targets_values CHECK (
        baseline_value > 0 AND target_value >= 0 AND target_value < baseline_value
    ),
    CONSTRAINT chk_targets_scope_id CHECK (
        (scope_type = 'COMMUNITY' AND scope_id IS NULL) OR
        (scope_type IN ('UNIT', 'BUILDING') AND scope_id IS NOT NULL)
    )
);

-- =============================================================================
-- 7. PERFORMANCE INDEXES
-- =============================================================================

CREATE INDEX idx_floors_building_id
    ON floors (building_id);

CREATE INDEX idx_units_floor_id
    ON units (floor_id);

CREATE INDEX idx_meters_unit_utility
    ON meters (unit_id, utility_type);

CREATE INDEX idx_users_role_unit_building
    ON users (role, unit_id, building_id);

CREATE INDEX idx_readings_meter_recorded_at
    ON readings (meter_id, recorded_at DESC);

CREATE INDEX idx_readings_recorded_at
    ON readings (recorded_at DESC);

CREATE INDEX idx_thresholds_scope_active
    ON thresholds (scope_type, scope_id, utility_type, period)
    WHERE is_active = TRUE;

CREATE INDEX idx_alerts_status_triggered_at
    ON alerts (status, triggered_at DESC);

CREATE INDEX idx_alerts_scope_utility
    ON alerts (scope_type, scope_id, utility_type);

CREATE INDEX idx_targets_scope_dates
    ON targets (scope_type, scope_id, utility_type, start_date, end_date)
    WHERE is_active = TRUE;

-- =============================================================================
-- 8. AUTOMATIC updated_at TRIGGERS
-- =============================================================================

CREATE TRIGGER trg_buildings_updated_at
    BEFORE UPDATE ON buildings
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_floors_updated_at
    BEFORE UPDATE ON floors
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_units_updated_at
    BEFORE UPDATE ON units
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_meters_updated_at
    BEFORE UPDATE ON meters
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_users_updated_at
    BEFORE UPDATE ON users
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_thresholds_updated_at
    BEFORE UPDATE ON thresholds
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

CREATE TRIGGER trg_targets_updated_at
    BEFORE UPDATE ON targets
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- =============================================================================
-- 9. HELPER VIEW FOR UNIT & BUILDING ROLLUPS
-- =============================================================================

CREATE OR REPLACE VIEW v_meter_hierarchy AS
SELECT
    m.id                AS meter_id,
    m.meter_code,
    m.utility_type,
    m.unit_of_measure,
    m.is_active         AS meter_is_active,
    u.id                AS unit_id,
    u.unit_number,
    u.unit_type,
    f.id                AS floor_id,
    f.floor_number,
    f.label             AS floor_label,
    b.id                AS building_id,
    b.name              AS building_name,
    b.code              AS building_code
FROM meters m
JOIN units u     ON u.id = m.unit_id
JOIN floors f    ON f.id = u.floor_id
JOIN buildings b ON b.id = f.building_id;

COMMIT;