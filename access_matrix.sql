-- access_matrix.sql
-- User access control matrix: users, roles, role privileges and direct grants.
-- Requires 12.2+ (written for 19c) and a DBA account or SELECT_CATALOG_ROLE.
-- Run:    sqlplus -s / as sysdba @access_matrix.sql
-- Output: access_summary.csv  one row per user
--         access_detail.csv   every privilege, DIRECT or via ROLE
--         access_admin.csv    password file users (SYSDBA, SYSOPER, ...)
-- Not covered: PUBLIC grants (see direct_grants.sql) and SYSDBA access through
-- the OS dba group (check with: getent group dba).

WHENEVER SQLERROR EXIT FAILURE

-- Multitenant: uncomment and set the PDB name, then run once per PDB.
-- Rename the spool files for each PDB so they are not overwritten.
-- ALTER SESSION SET CONTAINER = YOUR_PDB;

SET MARKUP CSV ON QUOTE ON
SET PAGESIZE 50000
SET FEEDBACK OFF TRIMSPOOL ON
SET TERMOUT OFF

-- 1. SUMMARY: one row per user
SPOOL access_summary.csv
SELECT u.username,
       u.account_status,
       u.profile,
       (SELECT LISTAGG(r.granted_role, ', ' ON OVERFLOW TRUNCATE)
                 WITHIN GROUP (ORDER BY r.granted_role)
          FROM (SELECT DISTINCT grantee, granted_role FROM dba_role_privs) r
         WHERE r.grantee = u.username) AS roles,
       (SELECT LISTAGG(s.privilege, ', ' ON OVERFLOW TRUNCATE)
                 WITHIN GROUP (ORDER BY s.privilege)
          FROM (SELECT DISTINCT grantee, privilege FROM dba_sys_privs) s
         WHERE s.grantee = u.username) AS direct_system_privs,
       (SELECT COUNT(*) FROM dba_tab_privs t
         WHERE t.grantee = u.username) AS direct_object_privs
FROM   dba_users u
WHERE  u.oracle_maintained = 'N'
ORDER  BY u.username;
SPOOL OFF

-- 2. DETAIL: every privilege and where it comes from
-- Users with DBA produce many rows. Uncomment the NOT IN line to list
-- those roles without expanding them.
SPOOL access_detail.csv
WITH u AS (
  SELECT username FROM dba_users WHERE oracle_maintained = 'N'
),
rt AS (   -- roles, including roles granted to roles
  SELECT DISTINCT
         CONNECT_BY_ROOT rp.grantee AS username,
         rp.granted_role,
         SUBSTR(SYS_CONNECT_BY_PATH(rp.granted_role, ' > '), 4) AS role_path
  FROM   dba_role_privs rp
  START WITH rp.grantee IN (SELECT username FROM u)
  CONNECT BY NOCYCLE rp.grantee = PRIOR rp.granted_role
),
p AS (
  SELECT grantee, 'SYSTEM' AS priv_type, privilege,
         NULL AS object_name, admin_option AS can_regrant
  FROM   dba_sys_privs
  UNION ALL
  SELECT grantee, 'OBJECT', privilege,
         owner || '.' || table_name, grantable
  FROM   dba_tab_privs
  UNION ALL
  SELECT grantee, 'COLUMN', privilege,
         owner || '.' || table_name || '.' || column_name, grantable
  FROM   dba_col_privs
)
SELECT u.username, 'DIRECT' AS source, NULL AS role_path,
       p.priv_type, p.privilege, p.object_name, p.can_regrant
FROM   u JOIN p ON p.grantee = u.username
UNION
SELECT rt.username, 'ROLE', rt.role_path,
       NVL(p.priv_type, '(no privileges)'),
       p.privilege, p.object_name, p.can_regrant
FROM   rt LEFT JOIN p
       ON  p.grantee = rt.granted_role
       -- AND p.grantee NOT IN ('DBA','IMP_FULL_DATABASE','EXP_FULL_DATABASE')
ORDER  BY 1, 2, 3, 4, 5, 6;
SPOOL OFF

-- 3. SYSDBA/SYSOPER etc. (not visible in the views above)
SPOOL access_admin.csv
SELECT * FROM v$pwfile_users;
SPOOL OFF
EXIT
