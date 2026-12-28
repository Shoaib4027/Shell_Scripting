-- direct_grants.sql
-- Privileges granted straight to users (outside any role), and PUBLIC grants
-- on application objects. Requires 12c+.
-- Multitenant: connect to the PDB, or ALTER SESSION SET CONTAINER first.
-- Review first: privileges containing ANY, and can_regrant = YES.

SET LINESIZE 200 PAGESIZE 5000
COLUMN username    FORMAT A30
COLUMN priv_type   FORMAT A9
COLUMN privilege   FORMAT A40
COLUMN object_name FORMAT A80
COLUMN can_regrant FORMAT A11
COLUMN owner       FORMAT A30
COLUMN table_name  FORMAT A60

-- 1. Direct system, object and column privileges
SELECT u.username, 'SYSTEM' AS priv_type, s.privilege,
       NULL AS object_name, s.admin_option AS can_regrant
FROM   dba_users u JOIN dba_sys_privs s ON s.grantee = u.username
WHERE  u.oracle_maintained = 'N'
UNION ALL
SELECT u.username, 'OBJECT', t.privilege,
       t.owner || '.' || t.table_name, t.grantable
FROM   dba_users u JOIN dba_tab_privs t ON t.grantee = u.username
WHERE  u.oracle_maintained = 'N'
UNION ALL
SELECT u.username, 'COLUMN', c.privilege,
       c.owner || '.' || c.table_name || '.' || c.column_name, c.grantable
FROM   dba_users u JOIN dba_col_privs c ON c.grantee = u.username
WHERE  u.oracle_maintained = 'N'
ORDER  BY 1, 2, 3;

-- 2. Grants to PUBLIC on non-Oracle objects (every user has these)
SELECT t.owner, t.table_name, t.privilege
FROM   dba_tab_privs t
JOIN   dba_users o ON o.username = t.owner
WHERE  t.grantee = 'PUBLIC' AND o.oracle_maintained = 'N'
ORDER  BY 1, 2, 3;
