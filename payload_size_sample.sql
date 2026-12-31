-- Estimated input and output payload size per API, December partition, 1% sample.
-- Run in the PDB, one step at a time.
-- URN is not unique, so each side is reduced to one row per URN. Joining the raw
-- rows multiplies duplicates and never finishes.
-- 3052418208 is the row count of the details partition; update it for other months.
set linesize 200 pagesize 200
set timing on
column api_name format a40
column urn format a60

-- Step 1: save the sample once (the slow part). Uses a small work table.
create table IIBARCH.TMP_PAYLOAD_DEC26
tablespace IIB_ARCH_TBS_COMPRESS nologging parallel 32
as
select /*+ parallel(32) */ urn,
       nvl(lengthb(input_data),0)  as in_len,
       nvl(lengthb(output_data),0) as out_len
from   IIBARCH.API_DETAILS_26Q4 partition (DEC_26) sample block (1);

-- Step 2: show the most repeated URNs.
select /*+ parallel(16) */ urn, count(*) as cnt
from   IIBARCH.TMP_PAYLOAD_DEC26
group  by urn
order  by cnt desc
fetch first 20 rows only;

-- Step 3: the report.
with k as (
  select urn, count(*) as cnt, sum(in_len) as in_b, sum(out_len) as out_b
  from   IIBARCH.TMP_PAYLOAD_DEC26
  group  by urn
),
s as (select count(*) as n from IIBARCH.TMP_PAYLOAD_DEC26),
u as (
  select /*+ no_merge no_merge(k) no_place_group_by leading(k a) use_hash(a)
             no_swap_join_inputs(a) pq_distribute(a hash hash) no_pq_replicate(a)
             px_join_filter(a) cardinality(a 10000000000) */
         k.urn, k.cnt, k.in_b, k.out_b,
         min(a.api_name) as lo, max(a.api_name) as hi
  from   k, IIBARCH.API_LOG_26Q4 partition (DEC_26) a
  where  a.urn = k.urn
  group  by k.urn, k.cnt, k.in_b, k.out_b
)
select /*+ parallel(32) */
       case when u.lo = u.hi then u.lo
            when u.lo is null then '(no API name)'
            else '(several APIs)' end                                           as api_name,
       round(sum(u.cnt) * 3052418208 / max(s.n))                                as est_rows,
       round(sum(u.in_b)  * 3052418208 / max(s.n) / power(1024,3), 2)           as est_input_gb,
       round(sum(u.out_b) * 3052418208 / max(s.n) / power(1024,3), 2)           as est_output_gb,
       round(sum(u.in_b + u.out_b) * 3052418208 / max(s.n) / power(1024,3), 2)  as est_total_gb
from   u, s
group  by case when u.lo = u.hi then u.lo
               when u.lo is null then '(no API name)'
               else '(several APIs)' end
order  by est_total_gb desc;

-- Step 4: clean up when finished.
-- drop table IIBARCH.TMP_PAYLOAD_DEC26 purge;
