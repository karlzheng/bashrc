#!/bin/bash

d=$(ls --color=tty -a -d */)

for i in $d;
do
    cd "$i" || continue
    if [ -d ".git" ];then
	is_svn=$(grep -c svn-remote .git/config)
	if [ "$is_svn" = 0 ];then
	    git pull
	else
	    gitsvnup
	fi
    fi
    cd ..
done
