-- Estimated input and output payload size per API, December partition, 1% sample.
-- Run in the PDB. For better accuracy change sample block (1) to sample block (5).
-- 3052418208 is the row count of the details partition; update it for other months.
set linesize 200 pagesize 200
set timing on
column api_name format a40

with d as (
  select /*+ materialize */ urn,
         nvl(lengthb(input_data),0)  as in_len,
         nvl(lengthb(output_data),0) as out_len
  from   IIBARCH.API_DETAILS_26Q4 partition (DEC_26) sample block (1)
),
s as (select count(*) as n from d),
g as (
  select /*+ no_merge leading(d a) use_hash(a) no_swap_join_inputs(a)
             pq_distribute(a hash hash) no_pq_replicate(a)
             px_join_filter(a) no_place_group_by */
         a.api_name, count(*) as cnt,
         sum(d.in_len) as in_bytes, sum(d.out_len) as out_bytes
  from   d, IIBARCH.API_LOG_26Q4 partition (DEC_26) a
  where  a.urn = d.urn
  group  by a.api_name
)
select /*+ parallel(16) */
       g.api_name,
       round(g.cnt * 3052418208 / s.n)                             as est_rows,
       round(g.in_bytes  * 3052418208 / s.n / power(1024,3), 2)    as est_input_gb,
       round(g.out_bytes * 3052418208 / s.n / power(1024,3), 2)    as est_output_gb,
       round((g.in_bytes + g.out_bytes) * 3052418208 / s.n / power(1024,3), 2) as est_total_gb
from   g, s
order  by est_total_gb desc;
