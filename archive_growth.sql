-- archive_growth.sql
-- Space added per table for the last 3 complete months, largest first.
-- Expects month-named partitions such as NOV_26 (MON_YY).
-- Usage (in the PDB): @archive_growth.sql SCHEMA1,SCHEMA2     (no spaces)
-- The first row should be the grand total. SYS_NAMED_GB is space in partitions
-- with system-generated names, which must be mapped to a month by date.
set define on verify off lines 200 pages 500
define schemas = '&1'
col m1 new_value m1 noprint
col m2 new_value m2 noprint
col m3 new_value m3 noprint
select to_char(add_months(trunc(sysdate,'MM'),-3),'MON"_"RR','NLS_DATE_LANGUAGE=ENGLISH') m1,
       to_char(add_months(trunc(sysdate,'MM'),-2),'MON"_"RR','NLS_DATE_LANGUAGE=ENGLISH') m2,
       to_char(add_months(trunc(sysdate,'MM'),-1),'MON"_"RR','NLS_DATE_LANGUAGE=ENGLISH') m3
from dual;
col owner for a20
col tab for a35
with seg as (
 select s.owner,
        coalesce(l.table_name, i.table_name, s.segment_name) tab,
        upper(coalesce(l.partition_name, s.partition_name)) part,
        s.bytes/power(1024,3) gb
 from dba_segments s
 left join dba_lob_partitions l
   on l.table_owner=s.owner and l.lob_name=s.segment_name
  and l.lob_partition_name=s.partition_name
 left join dba_indexes i
   on i.owner=s.owner and i.index_name=s.segment_name
 where instr(','||upper('&schemas')||',', ','||s.owner||',') > 0),
m as (
 select owner, tab,
        case when instr(part,'&m1') > 0 then gb else 0 end g1,
        case when instr(part,'&m2') > 0 then gb else 0 end g2,
        case when instr(part,'&m3') > 0 then gb else 0 end g3,
        case when part like 'SYS_P%' then gb else 0 end gs
 from seg)
select owner, tab,
       round(sum(g1)) "&m1", round(sum(g2)) "&m2", round(sum(g3)) "&m3",
       round(sum(g1+g2+g3)) total_gb,
       round(sum(gs)) sys_named_gb
from m
group by grouping sets ((owner,tab),())
having sum(g1+g2+g3+gs) > 1
order by total_gb desc;
undefine 1
