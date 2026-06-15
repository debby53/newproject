-- V4__Relax_market_listing_column_lengths.sql
-- Relax marketplace text columns so listings can be stored without varchar overflow.

ALTER TABLE market_listings
    ALTER COLUMN title TYPE TEXT USING title::TEXT,
    ALTER COLUMN description TYPE TEXT USING description::TEXT,
    ALTER COLUMN location TYPE TEXT USING location::TEXT,
    ALTER COLUMN image_url TYPE TEXT USING image_url::TEXT;
