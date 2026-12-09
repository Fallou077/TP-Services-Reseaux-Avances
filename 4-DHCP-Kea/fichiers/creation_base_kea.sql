-- Base et compte dédiés aux baux de Kea
CREATE DATABASE kea;
CREATE USER 'kea'@'localhost' IDENTIFIED BY 'KeaTP2026';
GRANT ALL PRIVILEGES ON kea.* TO 'kea'@'localhost';
FLUSH PRIVILEGES;
-- La journalisation binaire est-elle active ? (utile pour kea-admin)
SHOW VARIABLES LIKE 'log_bin';
