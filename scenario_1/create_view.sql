-- ============================================================
-- Project: Multicloud Database Operations
-- Scenario: Scenario 1 - Security & Audit
-- Author: Jacqueline Cruz Solis
-- Date: November 23rd, 2026
-- Description: Oracle Unified Auditing
-- Environment: AWS Production
-- ============================================================


-- create the view with safe columns only
CREATE VIEW vw_employees_public AS
SELECT 
    employee_id,
    first_name,
    last_name,
    email,
    hire_date,
    job_id,
    manager_id,
    department_id
FROM EMPLOYEES;

-- grant read access on the view to the application user
GRANT SELECT ON vw_employees_public TO hr_app_user;

-- 3. Ensure no direct privileges exist on the base table
REVOKE ALL ON EMPLOYEES FROM hr_app_user;
