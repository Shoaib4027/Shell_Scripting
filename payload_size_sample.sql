-- payload_size_sample.sql
-- Estimated input and output payload size per group (for example per API),
-- from a block sample of one partition of a very large details table.
--
-- Why a sample: VARCHAR2(32767) values over about 4,000 bytes are stored out
-- of line. Each needs a separate read that Exadata smart scan cannot offload.
-- A 1% sample does about 1% of those reads. Groups with few rows will be
-- rough or missing; raise sample_pct (for example 5) for better accuracy.
--
-- Get the details row count first:
--   select /*+ parallel(32) */ count(*) from <owner>.<details> partition (<part>);
-- Sizes are uncompressed data bytes, not disk usage.
-- Usage: sqlplus / as sysdba @payload_size_sample.sql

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
accept sample_pct  number default 1  prompt 'Sample percent [1]               : '
accept dop         number default 16 prompt 'Degree of parallelism [16]       : '

column group_name format a40

with d as (
  select /*+ materialize */ &&join_col as join_key,
         nvl(lengthb(&&in_col),0)  as in_len,
         nvl(lengthb(&&out_col),0) as out_len
  from   &&owner..&&details_tab partition (&&part_name) sample block (&&sample_pct)
),
s as (select count(*) as n from d),
g as (
  select /*+ no_merge leading(d a) use_hash(a) no_swap_join_inputs(a)
             pq_distribute(a hash hash) no_pq_replicate(a)
             px_join_filter(a) no_place_group_by */
         a.&&group_col as group_name, count(*) as cnt,
         sum(d.in_len) as in_bytes, sum(d.out_len) as out_bytes
  from   d, &&owner..&&log_tab partition (&&part_name) a
  where  a.&&join_col = d.join_key
  group  by a.&&group_col
)
select /*+ parallel(&&dop) */
       g.group_name,
       round(g.cnt * &&detail_rows / s.n)                             as est_rows,
       round(g.in_bytes  * &&detail_rows / s.n / power(1024,3), 2)    as est_input_gb,
       round(g.out_bytes * &&detail_rows / s.n / power(1024,3), 2)    as est_output_gb,
       round((g.in_bytes + g.out_bytes) * &&detail_rows / s.n / power(1024,3), 2) as est_total_gb
from   g, s
order  by est_total_gb desc;

undefine owner details_tab log_tab part_name join_col group_col in_col out_col detail_rows sample_pct dop
