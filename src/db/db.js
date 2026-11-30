require('dotenv').config();
const { Pool } = require('pg');

const DATABASE_URL = process.env.DATABASE_URL || 'postgresql://localhost:5432/prithon_mdm';

let pool = null;
let isConnected = false;

function initPool() {
    try {
        pool = new Pool({
            connectionString: DATABASE_URL,
            ssl: DATABASE_URL.includes('localhost') || DATABASE_URL.includes('127.0.0.1') 
                ? false 
                : { rejectUnauthorized: false },
            max: 20,
            idleTimeoutMillis: 30000,
            connectionTimeoutMillis: 5000
        });

        pool.on('error', (err) => {
            console.error('[POSTGRESQL] Unexpected error on idle client:', err.message);
        });
    } catch (e) {
        console.error('[POSTGRESQL] Failed to initialize connection pool:', e.message);
    }
}

initPool();

async function initDatabase() {
    if (!pool) return false;
    try {
        const client = await pool.connect();
        isConnected = true;
        console.log('[POSTGRESQL] Successfully connected to PostgreSQL Database engine.');

        // 1. Create Companies Table (was tenants)
        await client.query(`
            CREATE TABLE IF NOT EXISTS companies (
                id VARCHAR(64) PRIMARY KEY,
                shop_name VARCHAR(255) NOT NULL,
                owner_name VARCHAR(255) NOT NULL,
                company_name VARCHAR(255),
                company_code VARCHAR(16) UNIQUE NOT NULL,
                email VARCHAR(255) UNIQUE NOT NULL,
                phone VARCHAR(32),
                city VARCHAR(128),
                address TEXT,
                password_hash VARCHAR(255) NOT NULL,
                credits INT DEFAULT 20,
                created_at TIMESTAMPTZ DEFAULT NOW(),
                updated_at TIMESTAMPTZ DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_companies_code ON companies(company_code);
            CREATE INDEX IF NOT EXISTS idx_companies_email ON companies(email);

            -- Backward compatibility view
            CREATE OR REPLACE VIEW tenants AS
                SELECT id, shop_name, owner_name, company_name, company_code AS tenant_code,
                       company_code, email, phone, city, address, password_hash, credits,
                       created_at, updated_at
                FROM companies;
        `);

        // 2. Create Devices Table
        await client.query(`
            CREATE TABLE IF NOT EXISTS devices (
                device_id VARCHAR(64) PRIMARY KEY,
                company_id VARCHAR(64) REFERENCES companies(id) ON DELETE CASCADE,
                company_code VARCHAR(16) REFERENCES companies(company_code) ON DELETE SET NULL,
                brand VARCHAR(64),
                model VARCHAR(64),
                battery INT DEFAULT 100 CHECK (battery BETWEEN 0 AND 100),
                android_version VARCHAR(32),
                ip VARCHAR(64),
                last_seen TIMESTAMPTZ DEFAULT NOW(),
                online BOOLEAN DEFAULT FALSE,
                is_device_owner BOOLEAN DEFAULT FALSE,
                is_app_hidden BOOLEAN DEFAULT FALSE,
                status VARCHAR(32) DEFAULT 'NORMAL' CHECK (status IN ('NORMAL', 'LOCKED', 'RELEASED')),
                customer_name VARCHAR(255),
                customer_phone VARCHAR(32),
                loan_id VARCHAR(64),
                emi_amount NUMERIC(12, 2),
                due_date DATE,
                entered_imei VARCHAR(32),
                hardware_imei VARCHAR(32),
                imei_verified BOOLEAN DEFAULT FALSE,
                imei_status VARCHAR(32) DEFAULT 'PENDING' CHECK (imei_status IN (
                    'PENDING', 'RETAILER_VERIFIED', 'VERIFIED_MATCH', 'MISMATCH_WARNING', 'HARDWARE_DETECTED'
                )),
                apps JSONB DEFAULT '[]'::jsonb,
                latitude DOUBLE PRECISION,
                longitude DOUBLE PRECISION,
                location_accuracy REAL,
                location_address TEXT,
                location_updated_at TIMESTAMPTZ,
                created_at TIMESTAMPTZ DEFAULT NOW(),
                updated_at TIMESTAMPTZ DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_devices_company_id ON devices(company_id);
            CREATE INDEX IF NOT EXISTS idx_devices_company_code ON devices(company_code);
            CREATE INDEX IF NOT EXISTS idx_devices_entered_imei ON devices(entered_imei);
            CREATE INDEX IF NOT EXISTS idx_devices_status ON devices(status);
            CREATE INDEX IF NOT EXISTS idx_devices_online ON devices(online);
        `);

        // 3. Create Audit Logs Table
        await client.query(`
            CREATE TABLE IF NOT EXISTS audit_logs (
                id BIGSERIAL PRIMARY KEY,
                company_id VARCHAR(64) REFERENCES companies(id) ON DELETE SET NULL,
                device_id VARCHAR(64) REFERENCES devices(device_id) ON DELETE SET NULL,
                event_type VARCHAR(64) NOT NULL,
                ip_address VARCHAR(64),
                payload JSONB DEFAULT '{}'::jsonb,
                created_at TIMESTAMPTZ DEFAULT NOW()
            );
            CREATE INDEX IF NOT EXISTS idx_audit_company_id ON audit_logs(company_id);
            CREATE INDEX IF NOT EXISTS idx_audit_device_id ON audit_logs(device_id);
            CREATE INDEX IF NOT EXISTS idx_audit_event_type ON audit_logs(event_type);
            CREATE INDEX IF NOT EXISTS idx_audit_created_at ON audit_logs(created_at DESC);
        `);

        client.release();
        console.log('[POSTGRESQL] Core Schemas verified (tenants, devices, audit_logs).');
        return true;
    } catch (err) {
        console.warn(`[POSTGRESQL WARNING] Could not connect to PostgreSQL at ${DATABASE_URL}: ${err.message}`);
        console.warn('[POSTGRESQL WARNING] Automatic fallback to Atomic JSON Store is active.');
        isConnected = false;
        return false;
    }
}

async function query(text, params) {
    if (!pool || !isConnected) {
        throw new Error('PostgreSQL is not connected.');
    }
    return pool.query(text, params);
}

module.exports = {
    pool,
    initDatabase,
    query,
    isPostgresConnected: () => isConnected
};
