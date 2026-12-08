INSERT INTO quotes (rental_id, total_cents, status) VALUES (2, 4000, 'finalized');
INSERT INTO quote_lines (quote_id, kind, amount_cents) VALUES (1, 'base', 4000);
SELECT SUM(amount_cents) = 4000 AS ok FROM quote_lines WHERE quote_id = 1;
