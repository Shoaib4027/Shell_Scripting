-- db_compression_usage.sql
-- Whole database: table data by compression type, with MB per million rows.
-- Run in the PDB. Covers all schemas, months, partitions and subpartitions.
-- Table data only (no indexes or LOBs); table and type pairs over 1 GB.
-- Row counts come from optimizer statistics: check OLDEST_STATS and NO_STATS.
set lines 220 pages 1000
col owner for a20
col tab for a35
col compress_for for a18
with t as (
 select owner, table_name tab, '-' part, compression, compress_for, num_rows, last_analyzed
 from dba_tables where partitioned='NO'
 union all
 select table_owner, table_name, partition_name, compression, compress_for, num_rows, last_analyzed
 from dba_tab_partitions where composite='NO'
 union all
 select table_owner, table_name, subpartition_name, compression, compress_for, num_rows, last_analyzed
 from dba_tab_subpartitions),
s as (
 select owner, segment_name, nvl(partition_name,'-') part, bytes
 from dba_segments
 where segment_type in ('TABLE','TABLE PARTITION','TABLE SUBPARTITION'))
select t.owner, t.tab,
       case when t.compression='ENABLED' then nvl(t.compress_for,'ENABLED') else 'NONE' end compress_for,
       count(*) segments,
       round(sum(s.bytes)/power(1024,3)) gb,
       round(sum(t.num_rows)/1e6) million_rows,
       round(sum(case when t.num_rows>0 then s.bytes end)/power(1024,2)
             / nullif(sum(t.num_rows)/1e6,0)) mb_per_million_rows,
       sum(case when t.last_analyzed is null then 1 else 0 end) no_stats,
       min(t.last_analyzed) oldest_stats
from t join s on s.owner=t.owner and s.segment_name=t.tab and s.part=t.part
group by t.owner, t.tab,
         case when t.compression='ENABLED' then nvl(t.compress_for,'ENABLED') else 'NONE' end
having sum(s.bytes) > power(1024,3)
order by sum(s.bytes) desc;
