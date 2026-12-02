-- ============================================================
-- Project: Multicloud Database Operations
-- Scenario: Scenario 1 - Security & Audit
-- Author: Jacqueline Cruz Solis
-- Date: November 23rd, 2026
-- Description: Oracle Unified Auditing
-- Environment: AWS Production
-- ============================================================

-- check the default tablespace and temporary tablespace for hr schema 
SELECT username, default_tablespace, temporary_tablespace
FROM user_users;


-- create a new user for the HR application
CREATE USER hr_app_user IDENTIFIED BY "hr_password"
DEFAULT TABLESPACE SYSAUX 
TEMPORARY TABLESPACE temp
QUOTA 0 ON SYSAUX
account lock;

-- grant only the ability to log in 
GRANT CREATE SESSION TO hr_app_user;

-- grant the necessary privileges to the user
GRANT SELECT, INSERT, UPDATE (first_name, last_name, email, phone_number, hire_date, job_id, salary, commission_pct, manager_id, department_id) 
ON hr.employees TO hr_app_user;

GRANT SELECT ON hr.departments TO hr_app_user;
GRANT SELECT ON hr.jobs TO hr_app_user;
GRANT SELECT ON hr.countries TO hr_app_user;
GRANT SELECT ON hr.regions TO hr_app_user;
GRANT SELECT ON hr.locations TO hr_app_user;
GRANT SELECT ON hr.job_history TO hr_app_user;

