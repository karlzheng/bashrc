#!/bin/bash

function rm_tag_file()
{
	read -p "rm files: $* y|n" c
	if [ "x${c}" == "xy" ] || [ "x${c}" == "xY" ] || [ "x${c}" == "x" ];then
		local IFS=$'\n'
		echo "/bin/rm -rf $*"
		while [ "x$1" != x ];do
			if [ -f "$1" ] || [ -d "$1" ];then
				local d=${1%/}
				/bin/mv $d $d.dir.tmp
				/bin/rm -rf $d.dir.tmp &
			fi
			shift
		done
	else
		echo "Removing $* cancled !!"
	fi
}

if [ $# -ge 1 ];then
	if [ $1 == "clean" ];then
		rm_tag_file filenametags fullfilenametags cscope.files cscope.po.out cscope.out cscope.in.out tags ncscope.out pytags
	fi
else
	echo "$(date) lookuptags.sh $1"
	lookuptags.sh $1
	echo "$(date) gencscopetags.sh $1"
	gencscopetags.sh
	echo "$(date) gentags.sh  $1"
	gentags.sh $1
	date
	pytags.py
	date
fi
