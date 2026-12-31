-- Input and output payload size per API for 1 to 10 December, all rows (no sample).
-- Run in the PDB. One query, creates no table.
-- REQUEST_DATE_TIME is an assumed column name. Check the partition key first:
--   select name, column_name from dba_part_key_columns
--   where  owner = 'IIBARCH' and name in ('API_LOG_26Q4','API_DETAILS_26Q4');
-- URN is not unique, so details are reduced to one row per URN before the join.
-- Reads every long payload value, so run time grows with the number of days.
-- Try one day first. Change the dates in both places.
set linesize 200 pagesize 200
set timing on
column api_name format a40

with k as (
  select urn, count(*) as cnt,
         sum(nvl(lengthb(input_data),0))  as in_b,
         sum(nvl(lengthb(output_data),0)) as out_b
  from   IIBARCH.API_DETAILS_26Q4 partition (DEC_26)
  where  request_date_time >= date '2026-12-01'
  and    request_date_time <  date '2026-12-11'
  group  by urn
),
u as (
  select /*+ no_merge no_merge(k) no_place_group_by leading(k a) use_hash(a)
             no_swap_join_inputs(a) pq_distribute(a hash hash) no_pq_replicate(a)
             px_join_filter(a) cardinality(a 3000000000) */
         k.urn, k.cnt, k.in_b, k.out_b,
         min(a.api_name) as lo, max(a.api_name) as hi
  from   k, IIBARCH.API_LOG_26Q4 partition (DEC_26) a
  where  a.urn = k.urn
  and    a.request_date_time >= date '2026-12-01'
  and    a.request_date_time <  date '2026-12-11'
  group  by k.urn, k.cnt, k.in_b, k.out_b
)
select /*+ parallel(32) */
       case when lo = hi then lo
            when lo is null then '(no API name)'
            else '(several APIs)' end                       as api_name,
       sum(cnt)                                             as row_cnt,
       round(sum(in_b)  / power(1024,3), 2)           as input_gb,
       round(sum(out_b) / power(1024,3), 2)           as output_gb,
       round(sum(in_b + out_b) / power(1024,3), 2)    as total_gb
from   u
group  by case when lo = hi then lo
               when lo is null then '(no API name)'
               else '(several APIs)' end
order  by total_gb desc;
