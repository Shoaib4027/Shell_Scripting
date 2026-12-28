-- asm_diskgroup_usage.sql
-- ASM disk group and failgroup usage (run in CDB$ROOT or the ASM instance).
-- USABLE_GB allows for mirroring; RAW_FREE_GB does not.
set lines 200 pages 500
col name for a20
col dg for a20
col failgroup for a30
select name, type, state,
       round(total_mb/1024) raw_total_gb,
       round(free_mb/1024) raw_free_gb,
       round(required_mirror_free_mb/1024) mirror_reserve_gb,
       round(usable_file_mb/1024) usable_gb,
       round(100*(1-free_mb/nullif(total_mb,0)),1) used_pct
from v$asm_diskgroup;

select g.name dg, d.failgroup, count(*) disks,
       round(sum(d.total_mb)/1024) raw_gb,
       round(sum(d.free_mb)/1024) free_gb
from v$asm_disk d join v$asm_diskgroup g on g.group_number=d.group_number
group by g.name, d.failgroup
order by 1,2;
