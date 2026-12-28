#!/bin/bash
# Physical disk and cell disk capacity on Exadata storage cells (read-only).
# Usage (as root on a DB node): ./exadata_physical_storage.sh [cell_group_file]

CELL_GROUP="${1:-cell_group}"

if [[ ! -r "$CELL_GROUP" ]]
then
	echo "Cell group file not found: $CELL_GROUP" >&2
	exit 1
fi

echo "== Physical disks =="
dcli -g "$CELL_GROUP" -l root "cellcli -e list physicaldisk attributes name,diskType,physicalSize,status" || exit 1

echo "== Cell disks =="
dcli -g "$CELL_GROUP" -l root "cellcli -e list celldisk attributes name,size,freeSpace,status"
