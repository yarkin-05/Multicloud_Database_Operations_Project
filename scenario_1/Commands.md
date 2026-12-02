

```
select * from unified_audit_trail;
select audit_type, fga_policy_name, event_timestamp from unified_audit_trail;


```
registros generados por estas políticas se consultan

```
select * from DBA_AUDIT_POLICIES;
```
consultar las políticas de Auditoría Detallada (FGA) es


SELECT
  event_timestamp,
  db_user,
  action_name,
  fga_policy_name,
  object_schema,
  object_name,
  sql_text
FROM unified_audit_trail
WHERE audit_type = 'FineGrainedAudit'
ORDER BY event_timestamp DESC;