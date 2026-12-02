-- ============================================================
-- Project: Multicloud Database Operations
-- Scenario: Scenario 3 - Concurrency Incident
-- Author: Jacqueline Cruz Solis
-- Date: November 26th, 2026
-- Description: Locking and Blocking Sessions
-- Environment: AWS Production
-- ============================================================

-- Create a lock conflict
UPDATE HR.EMPLOYEES 
SET SALARY = SALARY + 100 
WHERE EMPLOYEE_ID = 100;
  -- from SYS

UPDATE HR.EMPLOYEES 
SET SALARY = SALARY + 200 
WHERE EMPLOYEE_ID = 100;
  -- from HR


-- Identify the blocking sessions and the objects they are locking

SELECT blocking_session, sid, serial#, wait_class, seconds_in_wait 
FROM   v$session
WHERE  blocking_session IS NOT NULL;


SELECT lo.session_id,
       s.serial#, -- session serial number
       lo.oracle_username, -- database username
       o.owner,
       o.object_name, 
       o.object_type, 
       lo.locked_mode
FROM   v$locked_object lo
JOIN   dba_objects o ON lo.object_id = o.object_id
LEFT JOIN v$session s ON lo.session_id = s.sid;

-- Document the blocking chain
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

-----------------------------------------
-- Locking Timout
-----------------------------------------

-- Alter ddl lock timeout to 20 seconds
ALTER SYSTEM SET ddl_lock_timeout = 20;
  -- both for SYS and HR


SHUTDOWN IMMEDIATE;
STARTUP;  
-- restart the database to clear the locks and reset the sessions

-- SELECT ... FOR UPDATE WAIT 10 strategy to avoid lock conflicts

SELECT * FROM HR.EMPLOYEES 
WHERE EMPLOYEE_ID = 100
FOR UPDATE WAIT 10;
  -- from SYS

-- no commit to show that after 10 seconsds, the blocked session will timeout and return an error message, allowing the user to take appropriate action.

UPDATE HR.EMPLOYEES 
SET SALARY = SALARY + 200 
WHERE EMPLOYEE_ID = 100;
  -- from HR






