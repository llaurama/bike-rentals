INSERT INTO payments (rental_id, provider, status, amount_cents) VALUES (2, 'legacy', 'captured', 4000);
SELECT COUNT(*) = 1 AS ok FROM rentals LEFT JOIN payments ON rental_id = rentals.id WHERE payments.id IS NULL;
