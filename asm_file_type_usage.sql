-- asm_file_type_usage.sql
-- Space in one ASM disk group by file type (run in CDB$ROOT or the ASM instance).
-- Usage: @asm_file_type_usage.sql DISKGROUP
-- GB is the file size; RAW_GB includes mirroring.
set define on verify off lines 200 pages 500
col dg for a20
col type for a25
select g.name dg, f.type, count(*) files,
       round(sum(f.bytes)/power(1024,3)) gb,
       round(sum(f.space)/power(1024,3)) raw_gb
from v$asm_file f join v$asm_diskgroup g on g.group_number=f.group_number
where g.name=upper('&1')
group by g.name, f.type
order by raw_gb desc;
undefine 1
