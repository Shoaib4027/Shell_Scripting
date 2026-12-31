-- payload_size_exact.sql
-- Exact input and output payload size per group (for example per API) for one
-- partition of a very large details table joined to its log table.
--
-- Heavy: reads every out-of-line payload value and hash joins both partitions.
-- Before running, check free temp (dba_temp_free_space) and free PX servers
-- (gv$px_process); the query needs about 2 x DOP PX servers.
-- Try payload_size_sample.sql first if an estimate is enough.
--
-- The hints stop the optimizer replicating the log table to every PX server
-- when its statistics are stale. Assumes the details side is the smaller one.
-- Sizes are uncompressed data bytes, not disk usage.
-- Usage: sqlplus / as sysdba @payload_size_exact.sql

set verify off
set linesize 200 pagesize 200 trimspool on
set timing on
accept owner       prompt 'Schema owner                     : '
accept details_tab prompt 'Details table (payload columns)  : '
accept log_tab     prompt 'Log table (group column)         : '
accept part_name   prompt 'Partition name (in both tables)  : '
accept join_col    prompt 'Join column                      : '
accept group_col   prompt 'Group by column (log table)      : '
accept in_col      prompt 'Input payload column  (VARCHAR2) : '
accept out_col     prompt 'Output payload column (VARCHAR2) : '
accept detail_rows prompt 'Row count of details partition   : '
accept log_rows    prompt 'Approx row count of log partition: '
accept dop         number default 64 prompt 'Degree of parallelism [64]       : '

column group_name format a40

select /*+ parallel(&&dop) no_merge(d) no_place_group_by leading(d a) use_hash(a)
           no_swap_join_inputs(a) pq_distribute(a hash hash) no_pq_replicate(a)
           cardinality(d &&detail_rows) cardinality(a &&log_rows) */
       a.&&group_col                                       as group_name,
       count(*)                                            as row_cnt,
       round(sum(d.in_len)  / power(1024,3), 2)            as input_gb,
       round(sum(d.out_len) / power(1024,3), 2)            as output_gb,
       round(sum(d.in_len + d.out_len) / power(1024,3), 2) as total_gb
from  (select &&join_col as join_key,
              nvl(lengthb(&&in_col),0)  as in_len,
              nvl(lengthb(&&out_col),0) as out_len
       from   &&owner..&&details_tab partition (&&part_name)) d,
       &&owner..&&log_tab partition (&&part_name) a
where  a.&&join_col = d.join_key
group  by a.&&group_col
order  by total_gb desc;

undefine owner details_tab log_tab part_name join_col group_col in_col out_col detail_rows log_rows dop
