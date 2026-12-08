INSERT INTO locations (name) VALUES ('Pier');
SELECT COUNT(*) = 2 AS ok FROM bikes JOIN locations ON location_id = locations.id WHERE name = 'Original';
