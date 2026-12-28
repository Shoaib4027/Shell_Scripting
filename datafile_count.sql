-- datafile_count.sql
-- Datafiles, allocated size and maximum size per tablespace (run in the PDB).
-- A smallfile tablespace near 1022-1023 files cannot take more datafiles.
set lines 200 pages 500
col tablespace_name for a30
select d.tablespace_name, t.bigfile, count(*) files,
       round(sum(d.bytes)/power(1024,3)) alloc_gb,
       round(sum(greatest(d.bytes,d.maxbytes))/power(1024,3)) max_gb
from dba_data_files d join dba_tablespaces t
  on t.tablespace_name=d.tablespace_name
group by d.tablespace_name, t.bigfile
order by files desc;
