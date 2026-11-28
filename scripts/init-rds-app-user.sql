-- Run as evershop_admin over TLS against evershop-mysql-lab

-- 1. Runtime application user: minimum DML privileges only
CREATE USER IF NOT EXISTS 'evershop_app'@'%'
  IDENTIFIED WITH AWSAuthenticationPlugin AS 'RDS'
  REQUIRE SSL;

GRANT SELECT, INSERT, UPDATE, DELETE
  ON evershop.* TO 'evershop_app'@'%';

-- 2. Schema migration user: DDL + DML privileges for controlled migrations
CREATE USER IF NOT EXISTS 'evershop_migrator'@'%'
  IDENTIFIED WITH AWSAuthenticationPlugin AS 'RDS'
  REQUIRE SSL;

GRANT SELECT, INSERT, UPDATE, DELETE, CREATE, ALTER, INDEX, REFERENCES, DROP
  ON evershop.* TO 'evershop_migrator'@'%';

FLUSH PRIVILEGES;

SELECT user, host, plugin, ssl_type
  FROM mysql.user
 WHERE user IN ('evershop_app', 'evershop_migrator');
