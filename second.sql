-- ============================================================
-- Project: Multicloud Database Operations
-- Scenario: Scenario 3 - Concurrency Incident
-- Author: Jacqueline Cruz Solis
-- Date: November 27th, 2026
-- Description: Locking and Blocking Sessions
-- Environment: AWS Production
-- ============================================================

-- create user HR_MONITOR
CREATE USER hr_monitor IDENTIFIED BY hola
  DEFAULT TABLESPACE SYSAUX
  TEMPORARY TABLESPACE temp
  QUOTA UNLIMITED ON SYSAUX;


GRANT CREATE SESSION TO hr_monitor; -- create session
GRANT SELECT ON V_$SESSION TO hr_monitor; -- select on view of v$session
GRANT ALTER SYSTEM TO hr_monitor; -- alter system

CREATE TABLE lock_monitor_log (
    log_id          NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    sid             NUMBER,
    serial#         NUMBER,
    blocking_sid    NUMBER,
    username        VARCHAR2(30),
    event           VARCHAR2(64),
    seconds_in_wait NUMBER,
    action_taken    VARCHAR2(30),  -- 'WARNING' or 'KILLED'
    log_time        TIMESTAMP DEFAULT SYSTIMESTAMP
);

CREATE OR REPLACE PROCEDURE monitor_row_lock_conflicts AS
    v_threshold_seconds  CONSTANT NUMBER := 60;   -- 60 seconds
    v_grace_seconds      CONSTANT NUMBER := 30;   -- 30 seconds
    v_error_message      VARCHAR2(4000);
BEGIN
    -- log warnings for newly appearing blocking sessions (> 60 seconds)
    FOR r IN (
        SELECT s.sid, s.serial#, s.username, s.event,
               s.seconds_in_wait, s.blocking_session
        FROM v$session s
        WHERE s.blocking_session IS NOT NULL
          AND s.seconds_in_wait > v_threshold_seconds
          AND NOT EXISTS (
              SELECT 1 FROM lock_monitor_log l
              WHERE l.sid = s.sid
                AND l.serial# = s.serial#
                AND l.action_taken = 'WARNING'
                AND l.log_time > SYSTIMESTAMP - INTERVAL '10' MINUTE
          )
    ) LOOP
        INSERT INTO lock_monitor_log
            (sid, serial#, blocking_sid, username, event, seconds_in_wait, action_taken)
        VALUES
            (r.sid, r.serial#, r.blocking_session, r.username, r.event, r.seconds_in_wait, 'WARNING');
        COMMIT;
    END LOOP;

    -- terminate sessions that have been warned and remain blocked beyond 30 seconds
    FOR r IN (
        SELECT s.sid, s.serial#, s.username, s.event,
               s.seconds_in_wait, s.blocking_session
        FROM v$session s
        WHERE s.blocking_session IS NOT NULL
          AND s.seconds_in_wait > (v_threshold_seconds + v_grace_seconds)
          AND EXISTS (
              SELECT 1 FROM lock_monitor_log l
              WHERE l.sid = s.sid
                AND l.serial# = s.serial#
                AND l.action_taken = 'WARNING'
                AND l.log_time <= SYSTIMESTAMP - INTERVAL '30' SECOND
          )
          AND NOT EXISTS (
              SELECT 1 FROM lock_monitor_log l
              WHERE l.sid = s.sid
                AND l.serial# = s.serial#
                AND l.action_taken = 'KILLED'
          )
    ) LOOP
        BEGIN
            EXECUTE IMMEDIATE
                'ALTER SYSTEM KILL SESSION ''' || r.sid || ',' || r.serial# || ''' IMMEDIATE';
            INSERT INTO lock_monitor_log
                (sid, serial#, blocking_sid, username, event, seconds_in_wait, action_taken)
            VALUES
                (r.sid, r.serial#, r.blocking_session, r.username, r.event, r.seconds_in_wait, 'KILLED');
            COMMIT;
        EXCEPTION
            WHEN OTHERS THEN
                v_error_message := 'Kill session failed: ' || SUBSTR(SQLERRM, 1, 4000);
                -- session may have been released or already killed; log error and continue
                INSERT INTO lock_monitor_log
                    (sid, serial#, blocking_sid, username, event, seconds_in_wait, action_taken)
                VALUES
                    (r.sid, r.serial#, r.blocking_session, r.username, r.event, r.seconds_in_wait, 'KILL_FAILED: ' || v_error_message);
                COMMIT;
        END;
    END LOOP;
END;
/


BEGIN
    DBMS_SCHEDULER.CREATE_JOB (
        job_name        => 'JOB_MONITOR_ROW_LOCKS',
        job_type        => 'STORED_PROCEDURE',
        job_action      => 'MONITOR_ROW_LOCK_CONFLICTS',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=SECONDLY;INTERVAL=10',
        enabled         => TRUE,
        auto_drop       => FALSE,
        comments        => 'Detect row lock blocking, warn first then kill after grace period'
    );
END;
/

SELECT * from lock_monitor_log;