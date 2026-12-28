-- db_usage_by_tablespace.sql
-- Whole database: used space per tablespace, split by data, index and LOB.
-- Run in the PDB. Covers all schemas. The last row is the total.
set lines 220 pages 1000
col tablespace_name for a30
select tablespace_name, count(*) segments,
       round(sum(case when typ='DATA'  then gb else 0 end)) data_gb,
       round(sum(case when typ='INDEX' then gb else 0 end)) index_gb,
       round(sum(case when typ='LOB'   then gb else 0 end)) lob_gb,
       round(sum(case when typ='OTHER' then gb else 0 end)) other_gb,
       round(sum(gb)) total_gb,
       round(100*ratio_to_report(sum(gb)) over (partition by grouping(tablespace_name)),1) pct
from (select tablespace_name, bytes/power(1024,3) gb,
             case when segment_type like 'LOB%' then 'LOB'
                  when segment_type like 'INDEX%' then 'INDEX'
                  when segment_type like '%TABLE%' or segment_type='CLUSTER' then 'DATA'
                  else 'OTHER' end typ
      from dba_segments)
group by grouping sets ((tablespace_name),())
order by grouping(tablespace_name), sum(gb) desc;
