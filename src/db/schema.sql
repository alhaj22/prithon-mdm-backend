-- ============================================================
-- PRITHON ENTERPRISE MDM - SUPABASE POSTGRESQL SCHEMA
-- Version: 2.0 (Production Ready & Verified)
-- ============================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- ============================================================
-- 1. COMPANIES TABLE (was: tenants)
-- ============================================================
CREATE TABLE IF NOT EXISTS companies (
    id              VARCHAR(64)   PRIMARY KEY,
    shop_name       VARCHAR(255)  NOT NULL,
    owner_name      VARCHAR(255)  NOT NULL,
    company_name    VARCHAR(255),
    company_code    VARCHAR(16)   UNIQUE NOT NULL,
    email           VARCHAR(255)  UNIQUE NOT NULL,
    phone           VARCHAR(32),
    city            VARCHAR(128),
    address         TEXT,
    password_hash   VARCHAR(255)  NOT NULL,
    credits         INT           DEFAULT 20,
    created_at      TIMESTAMPTZ   DEFAULT NOW(),
    updated_at      TIMESTAMPTZ   DEFAULT NOW()
);

-- Fast Indexes
CREATE INDEX IF NOT EXISTS idx_companies_code  ON companies(company_code);
CREATE INDEX IF NOT EXISTS idx_companies_email ON companies(email);


-- ============================================================
-- 2. DEVICES TABLE
-- ============================================================
CREATE TABLE IF NOT EXISTS devices (
    device_id           VARCHAR(64)     PRIMARY KEY,
    
    -- Company Reference (ON DELETE CASCADE removes devices if company is removed)
    company_id          VARCHAR(64)     REFERENCES companies(id) ON DELETE CASCADE,
    company_code        VARCHAR(16)     REFERENCES companies(company_code) ON DELETE SET NULL,

    -- Hardware & System Info
    brand               VARCHAR(64),
    model               VARCHAR(64),
    battery             INT             DEFAULT 100 CHECK (battery BETWEEN 0 AND 100),
    android_version     VARCHAR(32),
    ip                  VARCHAR(64),
    last_seen           TIMESTAMPTZ     DEFAULT NOW(),
    online              BOOLEAN         DEFAULT FALSE,
    is_device_owner     BOOLEAN         DEFAULT FALSE,
    is_app_hidden       BOOLEAN         DEFAULT FALSE,
    status              VARCHAR(32)     DEFAULT 'NORMAL'
                            CHECK (status IN ('NORMAL', 'LOCKED', 'RELEASED')),

    -- Finance / EMI Customer Details
    customer_name       VARCHAR(255),
    customer_phone      VARCHAR(32),
    loan_id             VARCHAR(64),
    emi_amount          NUMERIC(12, 2),
    due_date            DATE,

    -- IMEI & Verification
    entered_imei        VARCHAR(32),
    hardware_imei       VARCHAR(32),
    imei_verified       BOOLEAN         DEFAULT FALSE,
    imei_status         VARCHAR(32)     DEFAULT 'PENDING'
                            CHECK (imei_status IN (
                                'PENDING', 
                                'RETAILER_VERIFIED', 
                                'VERIFIED_MATCH', 
                                'MISMATCH_WARNING', 
                                'HARDWARE_DETECTED'
                            )),

    -- Installed Applications (JSON Array)
    apps                JSONB           DEFAULT '[]'::jsonb,

    -- Real-time GPS Location
    latitude            DOUBLE PRECISION,
    longitude           DOUBLE PRECISION,
    location_accuracy   REAL,
    location_address    TEXT,
    location_updated_at TIMESTAMPTZ,

    created_at          TIMESTAMPTZ     DEFAULT NOW(),
    updated_at          TIMESTAMPTZ     DEFAULT NOW()
);

-- Indexes
CREATE INDEX IF NOT EXISTS idx_devices_company_id     ON devices(company_id);
CREATE INDEX IF NOT EXISTS idx_devices_company_code   ON devices(company_code);
CREATE INDEX IF NOT EXISTS idx_devices_entered_imei   ON devices(entered_imei);
CREATE INDEX IF NOT EXISTS idx_devices_status         ON devices(status);
CREATE INDEX IF NOT EXISTS idx_devices_online         ON devices(online);
CREATE INDEX IF NOT EXISTS idx_devices_location       ON devices USING GIST (point(longitude, latitude));


-- ============================================================
-- 3. AUDIT LOGS TABLE
-- ============================================================
CREATE TABLE IF NOT EXISTS audit_logs (
    id          BIGSERIAL       PRIMARY KEY,
    company_id  VARCHAR(64)     REFERENCES companies(id) ON DELETE SET NULL,
    device_id   VARCHAR(64)     REFERENCES devices(device_id) ON DELETE SET NULL,
    event_type  VARCHAR(64)     NOT NULL,
    ip_address  VARCHAR(64),
    payload     JSONB           DEFAULT '{}'::jsonb,
    created_at  TIMESTAMPTZ     DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_audit_company_id  ON audit_logs(company_id);
CREATE INDEX IF NOT EXISTS idx_audit_device_id   ON audit_logs(device_id);
CREATE INDEX IF NOT EXISTS idx_audit_event_type  ON audit_logs(event_type);
CREATE INDEX IF NOT EXISTS idx_audit_created_at  ON audit_logs(created_at DESC);


-- ============================================================
-- 4. AUTO updated_at TRIGGER (companies + devices)
-- ============================================================
CREATE OR REPLACE FUNCTION fn_set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER trg_companies_updated_at
    BEFORE UPDATE ON companies
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

CREATE OR REPLACE TRIGGER trg_devices_updated_at
    BEFORE UPDATE ON devices
    FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();


-- ============================================================
-- 5. ROW LEVEL SECURITY (RLS)
-- ============================================================
ALTER TABLE companies  ENABLE ROW LEVEL SECURITY;
ALTER TABLE devices    ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY policy_companies_isolation ON companies
    USING (id = current_setting('app.current_company_id', true)::VARCHAR);

CREATE POLICY policy_devices_isolation ON devices
    USING (company_id = current_setting('app.current_company_id', true)::VARCHAR);

CREATE POLICY policy_audit_isolation ON audit_logs
    USING (company_id = current_setting('app.current_company_id', true)::VARCHAR);


-- ============================================================
-- 6. BACKWARD COMPATIBILITY VIEW (Zero Backend Breakage)
-- ============================================================
CREATE OR REPLACE VIEW tenants AS
    SELECT id, shop_name, owner_name, company_name, company_code AS tenant_code,
           company_code, email, phone, city, address, password_hash, credits,
           created_at, updated_at
    FROM companies;
