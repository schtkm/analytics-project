-- US-03-06 | Historia poziomu lojalności i pseudonimizacja DimGuest.
BEGIN;

SELECT pg_advisory_xact_lock(20260205);
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE IF NOT EXISTS core.guest_identity (
    guest_id VARCHAR(50) PRIMARY KEY,
    guest_bk UUID NOT NULL UNIQUE DEFAULT gen_random_uuid()
);

CREATE TABLE IF NOT EXISTS staging.crm_guest_loyalty_events (
    guest_id VARCHAR(50) NOT NULL REFERENCES core.guest_identity (guest_id),
    effective_date DATE NOT NULL CHECK (isfinite(effective_date)),
    loyalty_tier TEXT NOT NULL CHECK (loyalty_tier IN ('BRONZE', 'SILVER', 'GOLD')),
    PRIMARY KEY (guest_id, effective_date)
);

REVOKE ALL ON core.guest_identity, staging.crm_guest_loyalty_events FROM PUBLIC;

DO $migration$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'mart' AND table_name = 'dim_guest' AND column_name = 'first_name'
    ) THEN
        IF EXISTS (SELECT 1 FROM mart.dim_guest GROUP BY guest_bk HAVING count(*) > 1) THEN
            RAISE EXCEPTION 'Migracja US-03-06 wymaga jednej wersji bazowej na gościa.';
        END IF;

        INSERT INTO core.guest_identity (guest_id)
        SELECT guest_bk FROM mart.dim_guest
        ON CONFLICT (guest_id) DO NOTHING;

        -- Aktualizacja klucza biznesowego zachowuje guest_sk i klucze obce faktów.
        UPDATE mart.dim_guest d
        SET guest_bk = i.guest_bk::text
        FROM core.guest_identity i
        WHERE i.guest_id = d.guest_bk;

        ALTER TABLE mart.dim_guest
            DROP COLUMN first_name,
            DROP COLUMN last_name,
            ALTER COLUMN guest_bk TYPE UUID USING guest_bk::uuid,
            ALTER COLUMN valid_from DROP DEFAULT,
            ALTER COLUMN valid_to DROP DEFAULT,
            ALTER COLUMN valid_from TYPE DATE USING '-infinity'::date,
            ALTER COLUMN valid_to TYPE DATE USING NULL::date,
            ALTER COLUMN valid_from SET NOT NULL,
            ADD COLUMN loyalty_tier TEXT CHECK (loyalty_tier IN ('BRONZE', 'SILVER', 'GOLD')),
            ADD COLUMN is_current BOOLEAN GENERATED ALWAYS AS (valid_to IS NULL) STORED,
            ADD COLUMN valid_period DATERANGE
                GENERATED ALWAYS AS (daterange(valid_from, valid_to, '[)')) STORED,
            ADD CONSTRAINT fk_dim_guest_identity FOREIGN KEY (guest_bk)
                REFERENCES core.guest_identity (guest_bk),
            ADD CONSTRAINT ck_dim_guest_period CHECK (
                valid_from < 'infinity'::date
                AND (valid_to IS NULL OR (isfinite(valid_to) AND valid_from < valid_to))
            ),
            ADD CONSTRAINT uq_dim_guest_version UNIQUE (guest_bk, valid_from),
            ADD CONSTRAINT ex_dim_guest_overlap EXCLUDE USING gist
                (guest_bk WITH =, valid_period WITH &&) DEFERRABLE INITIALLY DEFERRED;
    END IF;
END;
$migration$;

CREATE INDEX IF NOT EXISTS idx_fct_reservations_primary_guest
    ON mart.fct_reservations (primary_guest_sk);
CREATE INDEX IF NOT EXISTS idx_fct_room_night_primary_guest
    ON mart.fct_room_night (primary_guest_sk);

CREATE OR REPLACE VIEW core.guest_versions AS
SELECT i.guest_id, d.guest_sk, d.valid_period
FROM core.guest_identity i
JOIN mart.dim_guest d ON d.guest_bk = i.guest_bk;

REVOKE ALL ON core.guest_versions FROM PUBLIC;

-- Obejmuje także pobyty, dla których nie powstaje pokojonoc.
CREATE OR REPLACE VIEW mart.v_stay_guest_loyalty AS
SELECT s.stay_id AS stay_bk, s.actual_check_in, d.guest_sk, d.guest_bk, d.loyalty_tier
FROM core.clean_pms_stays s
JOIN core.guest_identity i ON i.guest_id = s.guest_id
JOIN mart.dim_guest d ON d.guest_bk = i.guest_bk AND d.valid_period @> s.actual_check_in;

CREATE OR REPLACE FUNCTION core.seed_dim_guest()
RETURNS void
LANGUAGE plpgsql
AS $seed$
BEGIN
    PERFORM pg_advisory_xact_lock(20260205);

    INSERT INTO core.guest_identity (guest_id)
    SELECT guest_id FROM core.clean_pms_guests
    ON CONFLICT (guest_id) DO NOTHING;

    INSERT INTO mart.dim_guest (guest_bk, valid_from)
    SELECT i.guest_bk, '-infinity'::date
    FROM core.guest_identity i
    WHERE NOT EXISTS (
        SELECT 1 FROM mart.dim_guest d
        WHERE d.guest_bk = i.guest_bk AND d.valid_from = '-infinity'::date
    );
END;
$seed$;

CREATE OR REPLACE FUNCTION core.apply_guest_loyalty(changed_guests VARCHAR[])
RETURNS void
LANGUAGE plpgsql
AS $apply$
BEGIN
    PERFORM pg_advisory_xact_lock(20260205);

    CREATE TEMP TABLE guest_loyalty_timeline ON COMMIT DROP AS
    WITH affected AS (
        SELECT guest_id, guest_bk FROM core.guest_identity WHERE guest_id = ANY (changed_guests)
    ),
    events AS (
        SELECT guest_bk, '-infinity'::date AS valid_from, NULL::text AS loyalty_tier
        FROM affected
        UNION ALL
        SELECT a.guest_bk, e.effective_date, e.loyalty_tier
        FROM affected a
        JOIN staging.crm_guest_loyalty_events e USING (guest_id)
    ),
    ordered AS (
        SELECT *, lag(loyalty_tier) OVER (PARTITION BY guest_bk ORDER BY valid_from) AS previous_tier
        FROM events
    )
    SELECT guest_bk, loyalty_tier, valid_from,
           lead(valid_from) OVER (PARTITION BY guest_bk ORDER BY valid_from) AS valid_to
    FROM ordered
    WHERE valid_from = '-infinity'::date OR loyalty_tier IS DISTINCT FROM previous_tier;

    INSERT INTO mart.dim_guest AS d (guest_bk, loyalty_tier, valid_from, valid_to, is_active)
    SELECT t.guest_bk, t.loyalty_tier, t.valid_from, t.valid_to, base.is_active
    FROM pg_temp.guest_loyalty_timeline t
    JOIN mart.dim_guest base ON base.guest_bk = t.guest_bk AND base.valid_from = '-infinity'::date
    ON CONFLICT ON CONSTRAINT uq_dim_guest_version DO UPDATE
    SET valid_to = EXCLUDED.valid_to
    WHERE d.valid_to IS DISTINCT FROM EXCLUDED.valid_to;

    -- Przepnij fakty przed usunięciem granic wersji, które po spóźnionym zdarzeniu
    -- przestały oznaczać zmianę poziomu. Pozostałe granice zachowują guest_sk.
    UPDATE mart.fct_reservations f
    SET primary_guest_sk = version.guest_sk
    FROM mart.dim_guest old, mart.dim_date day,
         pg_temp.guest_loyalty_timeline t
         JOIN mart.dim_guest version USING (guest_bk, valid_from)
    WHERE f.primary_guest_sk = old.guest_sk
      AND f.arrival_date_sk = day.date_sk
      AND old.guest_bk = t.guest_bk
      AND version.valid_period @> day.full_date
      AND f.primary_guest_sk <> version.guest_sk;

    UPDATE mart.fct_room_night f
    SET primary_guest_sk = version.guest_sk
    FROM mart.dim_guest old, mart.dim_date day,
         pg_temp.guest_loyalty_timeline t
         JOIN mart.dim_guest version USING (guest_bk, valid_from)
    WHERE f.primary_guest_sk = old.guest_sk
      AND f.stay_date_sk = day.date_sk
      AND old.guest_bk = t.guest_bk
      AND version.valid_period @> day.full_date
      AND f.primary_guest_sk <> version.guest_sk;

    DELETE FROM mart.dim_guest old
    USING core.guest_identity i
    WHERE i.guest_id = ANY (changed_guests)
      AND old.guest_bk = i.guest_bk
      AND NOT EXISTS (
          SELECT 1 FROM pg_temp.guest_loyalty_timeline t
          WHERE t.guest_bk = old.guest_bk AND t.valid_from = old.valid_from
      );

    DROP TABLE pg_temp.guest_loyalty_timeline;
END;
$apply$;

REVOKE EXECUTE ON FUNCTION core.seed_dim_guest(), core.apply_guest_loyalty(VARCHAR[]) FROM PUBLIC;

COMMIT;
