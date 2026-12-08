UPDATE locations SET insurance_required = true WHERE name = 'Pier';
SELECT COUNT(*) = 2 AS ok FROM bikes JOIN locations ON location_id = locations.id WHERE NOT insurance_required;
