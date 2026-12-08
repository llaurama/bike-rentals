INSERT INTO partners (name) VALUES ('Harbor Hotel');
INSERT INTO reservations (bike_id, rider_id, days, channel, status) VALUES (2, 3, 1, 'partner', 'pending');
INSERT INTO partner_bookings (reservation_id, partner_id, external_id) VALUES (2, 1, 'hotel-5');
SELECT COUNT(*) = 1 AS ok FROM reservations WHERE channel = 'online';
