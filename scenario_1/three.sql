-- ============================================================
-- Project: Multicloud Database Operations
-- Scenario: Scenario 1 - Security & Audit
-- Author: Jacqueline Cruz Solis
-- Date: November 24th, 2026
-- Description: Fine-Grained Auditing for after-hours logons
-- Environment: AWS Production
-- ============================================================

-- Create a new user for auditing purposes
CREATE USER audit_owner
  IDENTIFIED BY "audit"
  ACCOUNT LOCK;

GRANT CREATE SESSION TO audit_owner; -- allow the user to log in
ALTER USER audit_owner QUOTA UNLIMITED ON USERS; -- allow the user to create objects in the USERS tablespace

CREATE TABLE audit_owner.login_audit (
  db_user      VARCHAR2(128),
  os_user      VARCHAR2(128),
  host         VARCHAR2(128),
  ip_address   VARCHAR2(64),
  logon_time   TIMESTAMP
);

-- 
CREATE TABLE audit_owner.logon_audit_dummy (
  id NUMBER
);


-- Remove public access to the audit tables
REVOKE ALL ON audit_owner.login_audit FROM PUBLIC;
REVOKE ALL ON audit_owner.logon_audit_dummy FROM PUBLIC;


-- Create a procedure to record after-hours logons
CREATE OR REPLACE PROCEDURE audit_owner.record_after_hours_logon(
  object_schema VARCHAR2,
  object_name   VARCHAR2,
  policy_name   VARCHAR2
) AS
PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
  INSERT INTO audit_owner.login_audit (
    db_user,
    os_user,
    host,
    ip_address,
    logon_time
  )
  VALUES (
    SYS_CONTEXT('USERENV', 'SESSION_USER'),
    SYS_CONTEXT('USERENV', 'OS_USER'),
    SYS_CONTEXT('USERENV', 'HOST'),
    SYS_CONTEXT('USERENV', 'IP_ADDRESS'),
    SYSTIMESTAMP
  );

  COMMIT;
END;
/

-- SYS invokes the handler through the FGA policy and LOGON trigger
GRANT EXECUTE ON audit_owner.record_after_hours_logon TO SYS;


BEGIN
  DBMS_FGA.ADD_POLICY(
    object_schema   => 'AUDIT_OWNER',
    object_name     => 'LOGON_AUDIT_DUMMY',
    policy_name     => 'AFTER_HOURS_LOGON_FGA',
    audit_condition => 'TO_NUMBER(TO_CHAR(SYSDATE, ''HH24'')) < 8 OR TO_NUMBER(TO_CHAR(SYSDATE, ''HH24'')) >= 18',
    audit_column    => NULL,
    handler_schema  => 'AUDIT_OWNER',
    handler_module  => 'RECORD_AFTER_HOURS_LOGON',
    enable          => TRUE,
    statement_types => 'SELECT'
  );
END;
/

-- ----------------------------------------------------------------
-- 5. CREATE THE LOGON TRIGGER
-- ----------------------------------------------------------------
-- FGA does not receive a database LOGON event directly.  This trigger
-- executes a SELECT against the dummy table after every successful logon.
-- FGA evaluates the time condition and calls the handler only when true.

CREATE OR REPLACE TRIGGER sys.trg_after_hours_logon
AFTER LOGON ON DATABASE
DECLARE
  v_count NUMBER;
BEGIN
  SELECT COUNT(*)
  INTO v_count
  FROM audit_owner.logon_audit_dummy;
EXCEPTION
  WHEN OTHERS THEN
    NULL;
END;
/

-- ----------------------------------------------------------------
-- 6. VERIFY THE OBJECTS
-- ----------------------------------------------------------------

SELECT policy_name, enabled
FROM dba_audit_policies
WHERE policy_name = 'AFTER_HOURS_LOGON_FGA';

SELECT trigger_name, status
FROM dba_triggers
WHERE trigger_name = 'TRG_AFTER_HOURS_LOGON';

-- Test outside hours only.  The policy handler should add a row.
SELECT COUNT(*) FROM audit_owner.logon_audit_dummy;

SELECT *
FROM audit_owner.login_audit
ORDER BY logon_time DESC;
