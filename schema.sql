-- ========================================================
-- PRITHON ENTERPRISE MDM - SUPABASE POSTGRESQL SCHEMA
-- Location: /backend/schema.sql
-- ========================================================

-- Enable UUID extension if needed in future
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- --------------------------------------------------------
-- 1. TENANTS TABLE (Companies / Retailers / Admins)
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS tenants (
    id VARCHAR(64) PRIMARY KEY,
    shop_name VARCHAR(255) NOT NULL,
    owner_name VARCHAR(255) NOT NULL,
    company_name VARCHAR(255),
    company VARCHAR(255),
    user_name VARCHAR(255),
    email VARCHAR(255) UNIQUE NOT NULL,
    phone VARCHAR(32),
    city VARCHAR(128),
    address TEXT,
    tenant_code VARCHAR(16) UNIQUE NOT NULL,
    company_code VARCHAR(16),
    password_hash VARCHAR(255) NOT NULL,
    credits INT DEFAULT 20,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Indexes for Fast Multi-Tenant Lookups
CREATE INDEX IF NOT EXISTS idx_tenants_code ON tenants(tenant_code);
CREATE INDEX IF NOT EXISTS idx_tenants_company_code ON tenants(company_code);
CREATE INDEX IF NOT EXISTS idx_tenants_email ON tenants(email);


-- --------------------------------------------------------
-- 2. DEVICES TABLE (Managed Android Smartphones / Tablets)
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS devices (
    device_id VARCHAR(64) PRIMARY KEY,
    tenant_id VARCHAR(64) REFERENCES tenants(id) ON DELETE CASCADE,
    tenant_code VARCHAR(16),
    company_id VARCHAR(64),
    company_code VARCHAR(16),

    -- Hardware & System Specs
    brand VARCHAR(64),
    model VARCHAR(64),
    battery INT DEFAULT 100,
    android_version VARCHAR(32),
    ip VARCHAR(64),
    last_seen VARCHAR(64),
    online BOOLEAN DEFAULT FALSE,
    is_device_owner BOOLEAN DEFAULT FALSE,
    is_app_hidden BOOLEAN DEFAULT FALSE,
    status VARCHAR(32) DEFAULT 'NORMAL', -- 'NORMAL', 'LOCKED', 'RELEASED'

    -- Finance & EMI Customer Details
    customer_name VARCHAR(255),
    customer_phone VARCHAR(32),
    loan_id VARCHAR(64),
    emi_amount VARCHAR(32),
    due_date VARCHAR(32),

    -- IMEI & Verification
    entered_imei VARCHAR(32),
    hardware_imei VARCHAR(32),
    imei_verified BOOLEAN DEFAULT FALSE,
    imei_status VARCHAR(32) DEFAULT 'PENDING', -- 'PENDING', 'RETAILER_VERIFIED'

    -- Telemetry & Installed Applications (JSON Array)
    apps JSONB DEFAULT '[]'::jsonb,

    -- Real-time GPS Location
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    location_accuracy REAL,
    location_address TEXT,
    location_updated_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Indexes for Device Performance & Search
CREATE INDEX IF NOT EXISTS idx_devices_tenant_id ON devices(tenant_id);
CREATE INDEX IF NOT EXISTS idx_devices_company_id ON devices(company_id);
CREATE INDEX IF NOT EXISTS idx_devices_company_code ON devices(company_code);
CREATE INDEX IF NOT EXISTS idx_devices_entered_imei ON devices(entered_imei);
CREATE INDEX IF NOT EXISTS idx_devices_status ON devices(status);
CREATE INDEX IF NOT EXISTS idx_devices_online ON devices(online);


-- --------------------------------------------------------
-- 3. AUDIT LOGS TABLE (Security Events, Commands, History)
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS audit_logs (
    id BIGSERIAL PRIMARY KEY,
    tenant_id VARCHAR(64) REFERENCES tenants(id) ON DELETE CASCADE,
    company_id VARCHAR(64),
    device_id VARCHAR(64),
    event_type VARCHAR(64) NOT NULL, -- e.g. 'DEVICE_LOCKED', 'DEVICE_UNLOCKED', 'WALLPAPER_SET'
    ip_address VARCHAR(64),
    payload JSONB DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Indexes for Fast Audit Retrieval
CREATE INDEX IF NOT EXISTS idx_audit_tenant_id ON audit_logs(tenant_id);
CREATE INDEX IF NOT EXISTS idx_audit_company_id ON audit_logs(company_id);
CREATE INDEX IF NOT EXISTS idx_audit_device_id ON audit_logs(device_id);
CREATE INDEX IF NOT EXISTS idx_audit_created_at ON audit_logs(created_at DESC);
