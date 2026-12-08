INSERT INTO bikes (code, daily_cents) VALUES ('City', 2000);
INSERT INTO riders (name) VALUES ('Kim');
INSERT INTO reservations (bike_id, rider_id, days, channel, status)
VALUES (2, 2, 2, 'online', 'confirmed');
INSERT INTO rentals (bike_id, rider_id, days, reservation_id) VALUES (2, 2, 2, 1);
INSERT INTO charges (rental_id, amount_cents) VALUES (2, 4000);
SELECT COUNT(*) = 1 AS ok FROM rentals WHERE reservation_id IS NULL;
