INSERT INTO corporate_accounts (name) VALUES ('Co-op');
INSERT INTO riders (name, corporate_account_id) VALUES ('Jae', 1);
SELECT COUNT(*) = 2 AS ok FROM riders WHERE corporate_account_id IS NULL;
