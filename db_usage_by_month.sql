-- db_usage_by_month.sql
-- Whole database: used space for every month found in partition names.
-- Run in the PDB. Recognises names such as NOV_26, NOV26 and NOV_2026.
-- Space without a month in its name is listed after the months:
--   SYSTEM-NAMED = generated partition names, OTHER PARTITION, NOT PARTITIONED.
-- The last row is the total.
set lines 220 pages 1000
col month_name for a18
with seg as (
 select s.segment_type, s.bytes/power(1024,3) gb,
        upper(coalesce(l.partition_name, ls.subpartition_name, s.partition_name)) part
 from dba_segments s
 left join dba_lob_partitions l
   on l.table_owner=s.owner and l.lob_name=s.segment_name
  and l.lob_partition_name=s.partition_name
 left join dba_lob_subpartitions ls
   on ls.table_owner=s.owner and ls.lob_name=s.segment_name
  and ls.lob_subpartition_name=s.partition_name),
x as (
 select segment_type, gb, part,
        regexp_substr(part,
         '(JAN|FEB|MAR|APR|MAY|JUN|JUL|AUG|SEP|OCT|NOV|DEC)_?(20)?[0-9]{2}') mon
 from seg),
y as (
 select gb,
        case when mon is not null then
          to_date(substr(mon,1,3)||substr(mon,-2),'MONRR','NLS_DATE_LANGUAGE=ENGLISH')
        end mon_dt,
        case when mon is not null then substr(mon,1,3)||'_'||substr(mon,-2)
             when part is null then 'NOT PARTITIONED'
             when part like 'SYS\_%' escape '\' then 'SYSTEM-NAMED'
             else 'OTHER PARTITION' end bucket,
        case when segment_type like 'LOB%' then 'LOB'
             when segment_type like 'INDEX%' then 'INDEX'
             when segment_type like '%TABLE%' or segment_type='CLUSTER' then 'DATA'
             else 'OTHER' end typ
 from x)
select case when grouping(bucket)=1 then 'TOTAL' else bucket end month_name,
       count(*) segments,
       round(sum(case when typ='DATA'  then gb else 0 end)) data_gb,
       round(sum(case when typ='INDEX' then gb else 0 end)) index_gb,
       round(sum(case when typ='LOB'   then gb else 0 end)) lob_gb,
       round(sum(case when typ='OTHER' then gb else 0 end)) other_gb,
       round(sum(gb)) total_gb,
       round(100*ratio_to_report(sum(gb)) over (partition by grouping(bucket)),1) pct
from y
group by grouping sets ((mon_dt,bucket),())
order by grouping(bucket), mon_dt nulls last, sum(gb) desc;
