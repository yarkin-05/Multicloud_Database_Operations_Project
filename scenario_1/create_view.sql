-- ============================================================
-- Project: Multicloud Database Operations
-- Scenario: Scenario 1 - Security & Audit
-- Author: Jacqueline Cruz Solis
-- Date: November 30th, 2026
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
FROM HR.EMPLOYEES;

-- grant read access on the view to the application user
GRANT SELECT ON vw_employees_public TO hr_app_user;

-- 3. Ensure no direct privileges exist on the base table
REVOKE ALL ON EMPLOYEES FROM hr_app_user;

---------------------------------------------------------

CREATE SEQUENCE audit_salary_seq
    START WITH 1
    INCREMENT BY 1
    NOCACHE
    NOCYCLE;

CREATE TABLE salary_audit_log (
    audit_id      NUMBER        PRIMARY KEY,
    employee_id   NUMBER,
    old_salary    NUMBER,
    new_salary    NUMBER,
    changed_by    VARCHAR2(128),
    change_time   TIMESTAMP     DEFAULT SYSTIMESTAMP
);

CREATE OR REPLACE TRIGGER trg_audit_salary_update
AFTER UPDATE OF salary ON hr.employees
FOR EACH ROW
BEGIN
    INSERT INTO salary_audit_log
        (audit_id, employee_id, old_salary, new_salary, changed_by, change_time)
    VALUES
        (audit_salary_seq.NEXTVAL,
         :OLD.employee_id,
         :OLD.salary,
         :NEW.salary,
         SYS_CONTEXT('USERENV', 'SESSION_USER'),
         SYSTIMESTAMP);
END;
/

select * from salary_audit_log;