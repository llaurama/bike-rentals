INSERT INTO bikes (code, daily_cents) VALUES ('Archive', 1250);
INSERT INTO riders (name) VALUES ('Pat');
INSERT INTO rentals (bike_id, rider_id, days) VALUES (1, 1, 3);
INSERT INTO charges (rental_id, amount_cents) VALUES (1, 3750);
SELECT EXISTS (SELECT FROM rentals WHERE returned_at IS NULL) AS ok;
