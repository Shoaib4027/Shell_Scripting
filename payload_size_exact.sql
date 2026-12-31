-- DO NOT RUN AS IS: URN is not unique, so this join multiplies duplicate rows,
-- inflates the sizes and may never finish. Use payload_size_sample.sql.
-- Exact input and output payload size per API, December partition.
-- Run in the PDB. Heavy: check free temp and free PX servers first.
set linesize 200 pagesize 200
set timing on
column api_name format a40

select /*+ parallel(64) no_merge(d) no_place_group_by leading(d a) use_hash(a)
           no_swap_join_inputs(a) pq_distribute(a hash hash) no_pq_replicate(a)
           cardinality(d 3052418208) cardinality(a 10000000000) */
       a.api_name,
       count(*)                                            as row_cnt,
       round(sum(d.in_len)  / power(1024,3), 2)            as input_gb,
       round(sum(d.out_len) / power(1024,3), 2)            as output_gb,
       round(sum(d.in_len + d.out_len) / power(1024,3), 2) as total_gb
from  (select urn,
              nvl(lengthb(input_data),0)  as in_len,
              nvl(lengthb(output_data),0) as out_len
       from   IIBARCH.API_DETAILS_26Q4 partition (DEC_26)) d,
       IIBARCH.API_LOG_26Q4 partition (DEC_26) a
where  a.urn = d.urn
group  by a.api_name
order  by total_gb desc;
