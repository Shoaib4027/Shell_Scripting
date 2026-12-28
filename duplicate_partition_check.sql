-- duplicate_partition_check.sql
-- Finds partitions that exist in both a table and its suffixed copy,
-- for example SALES_26Q4 and SALES_26Q4_HCC.
-- Usage (in the PDB): @duplicate_partition_check.sql SCHEMA _HCC
-- Similar row counts suggest duplicate data. Row counts come from optimizer
-- statistics, so confirm with real counts before dropping anything.
set define on verify off lines 220 pages 1000
col base_table for a35
col copy_table for a35
col partition_name for a25
col base_compress for a15
col copy_compress for a15
select b.table_name base_table, c.table_name copy_table, b.partition_name,
       b.num_rows base_rows, c.num_rows copy_rows,
       b.last_analyzed base_stats, c.last_analyzed copy_stats,
       b.compress_for base_compress, c.compress_for copy_compress
from dba_tab_partitions b
join dba_tab_partitions c
  on c.table_owner=b.table_owner
 and c.table_name=b.table_name||upper('&2')
 and c.partition_name=b.partition_name
where b.table_owner=upper('&1')
order by b.table_name, b.partition_position;
undefine 1
undefine 2
