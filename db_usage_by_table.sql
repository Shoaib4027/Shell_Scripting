-- db_usage_by_table.sql
-- Whole database: used space per table including its indexes and LOBs.
-- Run in the PDB. Covers all schemas and months.
-- Tables of 1 GB or less are not listed but are included in the last (total) row.
set lines 220 pages 1000
col owner for a20
col tab for a35
with x as (
 select s.owner, coalesce(b.table_name, i.table_name, s.segment_name) tab,
        case when s.segment_type like 'LOB%' then 'LOB'
             when s.segment_type like 'INDEX%' then 'INDEX'
             when s.segment_type like '%TABLE%' or s.segment_type='CLUSTER' then 'DATA'
             else 'OTHER' end typ,
        s.bytes/power(1024,3) gb
 from dba_segments s
 left join dba_lobs b on b.owner=s.owner and b.segment_name=s.segment_name
 left join dba_indexes i on i.owner=s.owner and i.index_name=s.segment_name),
t as (
 select owner, tab, grouping(tab) is_total, count(*) segments,
        sum(case when typ='DATA'  then gb else 0 end) data_gb,
        sum(case when typ='INDEX' then gb else 0 end) index_gb,
        sum(case when typ='LOB'   then gb else 0 end) lob_gb,
        sum(case when typ='OTHER' then gb else 0 end) other_gb,
        sum(gb) total_gb
 from x
 group by grouping sets ((owner,tab),())),
p as (
 select t.*, 100*ratio_to_report(total_gb) over (partition by is_total) pct from t)
select owner, case when is_total=1 then 'TOTAL' else tab end tab, segments,
       round(data_gb) data_gb, round(index_gb) index_gb, round(lob_gb) lob_gb,
       round(other_gb) other_gb, round(total_gb) total_gb, round(pct,1) pct
from p
where is_total=1 or total_gb > 1
order by is_total, p.total_gb desc;
