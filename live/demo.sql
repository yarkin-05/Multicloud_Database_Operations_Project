-- --------------------------------
-- Scenario 1: Unified Auditing and Fine-Grained Auditing
----------------------------------

-- display unified auditing status
SELECT parameter, value FROM v$option WHERE parameter = 'Unified Auditing'; 

-- salary query as HR
SELECT SALARY FROM HR.EMPLOYEES;

-- salary query as SYS
SELECT SALARY FROM HR.EMPLOYEES;

-- display audit records for salary access
SELECT event_timestamp, dbusername, object_name, sql_text
FROM unified_audit_trail
ORDER BY event_timestamp DESC;

-- display audit records for sys on salary column
SELECT event_timestamp, dbusername, sql_text
FROM unified_audit_trail
WHERE dbusername = 'SYS'
  AND object_name = 'EMPLOYEES'
  AND UPPER(sql_text) LIKE '%SALARY%'
ORDER BY event_timestamp DESC;

-- display audit records on non work hours
SELECT *
FROM audit_owner.login_audit
ORDER BY logon_time DESC;


-- demonstrate safe view access for hr_app_user
connect hr_app_user/hr_password;

-- demonstrate safe view access for hr_app_user
select * from sys.vw_employees_public;

-- ---------------------------------------------------------------------
-- Scenerio 3: Locking and Blocking Sessions
-- ---------------------------------------------------------------------

select salary from hr.employees;

update hr.employees 
set salary = salary + 100 
where employee_id = 100;
  -- blocking session SYS


select salary from hr.employees;

update hr.employees 
set salary = salary + 200 
where employee_id = 100;
  -- waiter session HR

  -- Identify the blocking sessions and the objects they are locking
SELECT LPAD(' ', (LEVEL - 1) * 2) || s.sid || ',' || s.serial# AS chain,
       s.blocking_session || ',' || b.serial# AS blocker, -- blocking session
       s.sid || ',' || s.serial# AS waiter, -- waiting session
       s.username, -- database username
       s.status, -- session status
       s.event, -- waiting event
       s.seconds_in_wait,
       o.owner || '.' || o.object_name AS object_name, -- object owner and name
       o.object_type, 
       s.sql_id
FROM   v$session s
LEFT JOIN v$session b
       ON s.blocking_session = b.sid
LEFT JOIN dba_objects o
       ON o.object_id = CASE
                          WHEN s.row_wait_obj# > 0 THEN s.row_wait_obj#
                          ELSE NULL
                        END
WHERE  s.blocking_session IS NOT NULL
   OR  s.sid IN (SELECT DISTINCT blocking_session
                 FROM   v$session
                 WHERE  blocking_session IS NOT NULL)
START WITH s.blocking_session IS NULL
       AND s.sid IN (SELECT DISTINCT blocking_session
                     FROM   v$session
                     WHERE  blocking_session IS NOT NULL)
CONNECT BY PRIOR s.sid = s.blocking_session;


-- Preventing Measure one
show parameter ddl_lock_timeout;


  -- non-blocking query with wait threshold
SELECT * from hr.employees
WHERE employee_id = 100
FOR UPDATE WAIT 10;

-- Preventing Measure two
Select * from lock_monitor_log;
