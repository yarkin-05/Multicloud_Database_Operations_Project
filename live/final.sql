-- ============================================================ 
-- Enable & Verify Unified / SYS Auditing 
-- ============================================================ 

-- Verify Unified Auditing parameter status 
SELECT parameter, value FROM v$option WHERE parameter = 'Unified Auditing'; 

-- Enable SYS auditing at instance level (requires SPFILE and DB restart) 
ALTER SYSTEM SET audit_sys_operations = TRUE SCOPE=SPFILE; 

-- ============================================================ 
-- Create Fine-Grained Audit (FGA) Policy for Salary Access 
-- ============================================================ 
BEGIN dbms_fga.add_policy( 
  object_schema = 'HR', 
  object_name = 'employees', 
  policy_name = 'salary_access_policy', 
  audit_column = 'salary', 
  enable = TRUE, 
  statement_types = 'insert, update, select, delete' 
  ); 
END;
/ 


-- Verify audit policy registration 
SELECT policy_name FROM dba_audit_policies;  


-- ============================================================ 
-- Dedicated Application User and Safe View (Least Privilege) 
-- ============================================================ 
CREATE USER hr_app_user IDENTIFIED BY "hr_password" 
DEFAULT TABLESPACE 
SYSAUX TEMPORARY TABLESPACE temp 
QUOTA 0 ON SYSAUX ACCOUNT LOCK; 

GRANT CREATE SESSION TO hr_app_user; 

-- Create public view hiding sensitive salary column 
CREATE VIEW vw_employees_public 
AS SELECT employee_id, first_name, last_name, email, hire_date, job_id, manager_id, department_id 
FROM HR.EMPLOYEES; 

GRANT SELECT ON vw_employees_public TO hr_app_user;
REVOKE ALL ON HR.EMPLOYEES FROM hr_app_user;

-- ============================================================ 
-- Update Audit Trigger 
-- ============================================================ 

CREATE OR REPLACE TRIGGER trg_audit_salary_update 
AFTER UPDATE OF salary ON hr.employees 
FOR EACH ROW 
BEGIN 
  INSERT INTO salary_audit_log ( audit_id, employee_id, old_salary, new_salary, changed_by, change_time ) 
  VALUES ( audit_salary_seq.NEXTVAL, :OLD.employee_id, :OLD.salary, :NEW.salary, SYS_CONTEXT('USERENV', 'SESSION\_USER'), SYSTIMESTAMP ); 
END; 
/





