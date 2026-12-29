#!/bin/bash
#===============================================================================
#
#		   FILE:  my_path_functions.sh
#
#		  USAGE:  for quickly change directories.
#
#	DESCRIPTION:
#
#		OPTIONS:  ---
#  REQUIREMENTS:  ---
#		   BUGS:  ---
#		  NOTES:  ---
#		 AUTHOR: Karl Zheng (), ZhengKarl#gmail.com
#		   BLOG: http://blog.csdn.net/zhengkarl
#		  WEIBO: http://weibo.com/zhengkarl
#		COMPANY: Alibaba
#		CREATED: 2012年05月21日 19时12分43秒 CST
#	   REVISION:  ---
#===============================================================================

function .()
{
		if [ $# -eq 0 ];then
				cd ".."
		else
			builtin . "$@"
		fi
}

function 。()
{
	read -p "call function '.()' y|n ?" c

	if [ "x${c}" == "xy" ] || [ "x${c}" == "x" ];then
		# shellcheck source=/dev/null
		. "$@"
	fi
}

function ..()
{
		if [ $# -eq 0 ];then
				cd "../.."
		else
			builtin .. "$@"
		fi
}

function ...()
{
		if [ $# -eq 0 ];then
				cd "../../.."
		else
			builtin ... "$@"
		fi
}

function ac()
{
	if [ -f ${HOME}/dev/${MYUSERNAME}/apwdpath ];then
		local tmpDir; tmpDir="$(cat ${HOME}/dev/${MYUSERNAME}/apwdpath)"
		if [ -d "${tmpDir/\~/${HOME}}" ];then
			builtin cd "${tmpDir/\~/${HOME}}" && unset "tmpDir"
		else
			echo "Not exist dir: ${tmpDir}"
		fi
	fi
}

function ap()
{
	if [ $# -ge 1 ];then
		if [ $1 == '.' ];then
			export PATH; PATH="$(pwd):$PATH"
			echo $PATH
			export LD_LIBRARY_PATH; LD_LIBRARY_PATH="$(pwd):${LD_LIBRARY_PATH}"
			echo $LD_LIBRARY_PATH
		fi
	else
		pwd | sed -e "s#^${HOME}#~#"
		[ -d ${HOME}/dev/${MYUSERNAME} ] || mkdir -p ${HOME}/dev/${MYUSERNAME}
		pwd | sed -e "s#^${HOME}#~#" > ${HOME}/dev/${MYUSERNAME}/apwdpath;
	fi
}

function apwd_abc()
{
		builtin pwd;
		local p; p=$(builtin pwd);
		grep -q "^$p$"	${HOME}/dev/${MYUSERNAME}/daily_path
		if [ $? != 0 ]; then
				builtin pwd >> ${HOME}/dev/${MYUSERNAME}/daily_path;
		fi
		wc -l ${HOME}/dev/${MYUSERNAME}/daily_path |awk '{print $1}' > \
		${HOME}/dev/${MYUSERNAME}/total_count
}

function ca()
{
		if [ ! -f ~/pwd.mk ];then
				echo "no ~/pwd.mk file"
				return 1;
		fi
		if [ ! -f ${HOME}/dev/${MYUSERNAME}/pwd_pos ]; then
				echo "1" > ${HOME}/dev/${MYUSERNAME}/pwd_pos;
				local  pwd_pos=1;
		else local pwd_pos; pwd_pos=$(cat ${HOME}/dev/${MYUSERNAME}/pwd_pos);
				#if [ ! -f ${HOME}/dev/${MYUSERNAME}/pwd_total_count ];then
						wc -l ~/pwd.mk |awk '{print $1}' > ${HOME}/dev/${MYUSERNAME}/pwd_total_count
				#fi
				local total_count; total_count=$(cat ${HOME}/dev/${MYUSERNAME}/pwd_total_count);
				((pwd_pos ++));
				if [ $pwd_pos -gt $total_count ];
				then pwd_pos=$(expr $pwd_pos - $total_count);
				fi
				echo $pwd_pos > ${HOME}/dev/${MYUSERNAME}/pwd_pos;
		fi
		local enter_dir; enter_dir=$(sed -n "$pwd_pos{p;q;}"  ~/pwd.mk)
		builtin cd "$enter_dir"
}

function cda()
{
	if [ -d /tmp/a ];then
		cd /tmp/a
	fi
}

function cdb()
{
	if [ -d /tmp/b ];then
		cd /tmp/b
	fi
}

function cdc()
{
	if [ -d arch/arm/configs ];then
		cd arch/arm/configs || return
		return 0;
	fi
	local prjn=""
	if [ $# -ge 1 ];then
		prjn=$1
	else
		if [ -f ${HOME}/dev/${MYUSERNAME}/androidProjectName ];then
			prjn=$(cat ${HOME}/dev/${MYUSERNAME}/androidProjectName)
		fi
	fi
	if [ -d device/ ];then
		local enter_dir_file=${HOME}/dev/${MYUSERNAME}/cd_enter_dirs
		: > ${enter_dir_file}
		local tmpDir
		if [ "x${prjn}" != "x" ];then
			while IFS= read -r tmpDir; do
				dirname "${tmpDir}" | grep "${prjn}" | tee -a "${enter_dir_file}"
			done < <(find device/ -name BoardConfig.mk)
		else
			while IFS= read -r tmpDir; do
				dirname "${tmpDir}" | tee -a "${enter_dir_file}"
			done < <(find device/ -name BoardConfig.mk)
		fi
		cd_dir_in_file
		return 0;
	fi
}

function cdd()
{
	local docdir=${HOME}/Documents/
	if [ -d ${docdir} ];then
		cd ${docdir}
	fi
}

function cdm()
{
	if [ -d arch/arm/mach-exynos4/ ];then
		cd arch/arm/mach-exynos4/ || return
	fi
	if [ -d arch/arm/mach-exynos/ ];then
		cd arch/arm/mach-exynos/
	fi
}

function cdo()
{
	export TIME_STYLE=long-iso
		local old_dir
	# shellcheck disable=SC2010
	old_dir=$(echo "$(ls -ltr | grep "^d" | awk '{print $8}' |\
		grep -E -v '^\.' | sed -n '1,1p')" | tac )
	echo cd ${old_dir}
	cd ${old_dir}
}

function cds()
{
	local sDev=dev1
	local newFile=${HOME}/${sDev}/server_path.mk

	if [ ! -d ${HOME}/person_tools ];then
		touch ~/server_path.mk
		pwd > ~/server_path.mk
	else
		local devlist=(dev1/2t/home/karlzheng dev2/sztv/changliang \
			dev3/home/karlzheng)
		local dev
		for dev in "${devlist[@]}"; do
			local file=${HOME}/${dev}/server_path.mk
			if [ -f ${file} ];then
				if [ ${newFile} -ot ${file}  ];then
					newFile=${file}
					sDev=${dev}
				fi
			fi
		done
		echo ${newFile}
		local cds_path; cds_path="$(cat ${newFile} | tr -d '\r')"
		echo "cd ${HOME}/${sDev%%/*}${cds_path}"
		builtin cd "${HOME}/${sDev%%/*}${cds_path}"
	fi
}

function ct()
{
	if [ $# -eq 1 ];then
		cat "$@"
	else
		local f=${HOME}/dev/${MYUSERNAME}/cd_enter_dirs
		: > ${f}
		echo \~/tmp >>	 ${f}
		echo \~/shellrc/script/ >>	${f}
		echo "/tmp" >>  ${f}
		cat -n ${f}
		cd_dir_in_file
	fi
}

function t.sh()
{
	local fn=${HOME}/tmp/tee.log

	cat ${fn}
}

function ctlog()
{
	local lfp=${HOME}/tmp/log/t

	mkdir -p ${lfp}
	cd ${lfp}
}

function ctt()
{
	mkdir -p ~/tmp/t
	cd ~/tmp/t
}

function cv()
{
	if [ ! -f ${HOME}/dev/${MYUSERNAME}/vim_cur_file_path ];
		then echo "no ${HOME}/dev/${MYUSERNAME}/vim_cur_file_path file";
	else
		local enter_dir; enter_dir="$(cat ${HOME}/dev/${MYUSERNAME}/vim_cur_file_path)";
		builtin cd "$enter_dir"
	fi
}

#http://tldp.org/LDP/abs/html/internal.html
function bash_get_keycode()
{
	local a;
	local esc_to=1
	if [ "${BASH_VERSINFO[0]}" -ge 4 ];then
		esc_to=0.05
	fi
	IFS='' read -srn1 a
    if [ "$a" == $'\x1b' ];then
        read -sn1 -t "$esc_to" a || { echo "esc"; return; }
        if [ "$a" == $'\x5b' ] || [ "$a" == 'O' ];then
            read -sn1 -t "$esc_to" a || return
            case "$a" in
                A)  echo "up";;
                B)  echo "down";;
                C)  echo "right";;
                D)  echo "left";;
            esac
        elif [ "$a" == $'\x7f' ] || [ "$a" == $'\x08' ];then
            echo "meta-bspace"
        else
            printf 'meta-%s\n' "$a"
        fi
    else
        if [ "x$a" == "xq" ] || [ "x$a" == "xQ" ];then
            echo "q"
		elif [ -z "$a" ] || [ "$a" == $'\r' ] || [ "$a" == $'\n' ];then
            echo "enter"
		elif [ "$a" == " " ];then
            echo "space"
		elif [ "$a" == $'\x7f' ] || [ "$a" == $'\x08' ];then
            echo "bspace"
        else
            case "$a" in
                $'\x01') echo "ctrl-a" ;;
                $'\x02') echo "ctrl-b" ;;
                $'\x04') echo "ctrl-d" ;;
                $'\x05') echo "ctrl-e" ;;
                $'\x06') echo "ctrl-f" ;;
                $'\x07') echo "ctrl-g" ;;
                $'\x0b') echo "ctrl-k" ;;
                $'\x0c') echo "ctrl-l" ;;
                $'\x0e') echo "ctrl-n" ;;
                $'\x10') echo "ctrl-p" ;;
                $'\x11') echo "ctrl-q" ;;
                $'\x12') echo "ctrl-r" ;;
                $'\x13') echo "ctrl-s" ;;
                $'\x15') echo "ctrl-u" ;;
                $'\x17') echo "ctrl-w" ;;
                $'\x19') echo "ctrl-y" ;;
                *) printf '%s\n' "$a" ;;
            esac
        fi
    fi
}

# shellcheck disable=SC2120
function cd_dir_in_file()
{
	if [ $# -eq 0 ];then
		local enter_dir_file=${HOME}/dev/${MYUSERNAME}/cd_enter_dirs
	else
		local enter_dir_file="$1"
	fi
	if [ ! -f "$enter_dir_file" ];then
		return 0
	fi
	local cur_pos=0
	local key=""
	local query=""
	local num_buf=""
	local in_search=0
	local do_search=0
	local search_start=0
	local search_fail=0
	local search_dir=-1
	local point=0
	local kill_buf=""
	local -a the_dirs=()
	while IFS= read -r file || [ -n "$file" ]; do
		the_dirs[$cur_pos]="$file"
		((cur_pos++))
	done < "$enter_dir_file"
	local cnt=${#the_dirs[@]}
	if [ $cnt -eq 0 ];then
		return 0
	fi
	if [ $cnt -eq 1 ];then
		builtin cd "${the_dirs[0]/\~/${HOME}}" || return
		return ;
	fi
	local nocase_orig
	nocase_orig=$(shopt -p nocasematch)
	shopt -s nocasematch
	local stty_orig
	stty_orig=$(stty -g 2>/dev/null)
	[ -n "$stty_orig" ] && stty -ixon -iexten dsusp undef discard undef reprint undef werase undef lnext undef status undef
	#trap 'stty icanon iexten echo echoe echok;printf "%-100s\r" " ";break;' SIGINT SIGHUP SIGTERM
	trap 'stty icanon iexten echo echoe echok;printf "\r\033[K\n";break;' SIGHUP SIGTERM

	cur_pos=0;
	while true;do
		local enter_dir="${the_dirs[cur_pos]}"
		if [ $in_search -eq 1 ];then
			local mode_label="reverse-i-search"
			[ $search_dir -eq 1 ] && mode_label="forward-i-search"
			if [ $search_fail -eq 1 ];then
				printf '\r\033[K%s\033[K' "(failed ${mode_label})'${query}': ${enter_dir}"
			else
				printf '\r\033[K%s\033[K' "(${mode_label})'${query}': ${enter_dir}"
			fi
			local after_len=$(( ${#query} - point + ${#enter_dir} + 3 ))
			[ $after_len -gt 0 ] && printf '\033[%dD' "$after_len"
		elif [ -n "$num_buf" ];then
			case "$num_buf" in
				*[!0-9]*)
					printf '\r\033[K%s\033[K' "Num: ${num_buf} ?"
					;;
				*)
					if [ "$num_buf" -ge 1 ] && [ "$num_buf" -le $cnt ];then
						printf '\r\033[K%s\033[K' "Num: ${num_buf} -> ${the_dirs[num_buf-1]} ?"
					else
						printf '\r\033[K%s\033[K' "Num: ${num_buf} (out of range 1-$cnt) ?"
					fi
					;;
			esac
		else
			printf '\r\033[K%s\033[K' "Enter: ${enter_dir} ?"
		fi

		key=$(bash_get_keycode)
		key="${key//$'\r'/}"
		do_search=0

		if [ $in_search -eq 1 ];then
			case "$key" in
				"enter" | "ENTER")
					if [ -d "${enter_dir/\~/${HOME}}" ];then
						printf '\r\033[K\n'
						builtin cd "${enter_dir/\~/${HOME}}"
						break
					else
						printf '\r\033[KNo dir:%s\n' "${enter_dir}"
					fi
					;;
				"esc" | "ctrl-g")
					in_search=0
					query=""
					point=0
					search_fail=0
					;;
				"ctrl-q")
					printf '\r\033[K'
					break
					;;
				"ctrl-r" | "up" | "ctrl-p")
					search_dir=-1
					do_search=1
					search_start=$((cur_pos - 1))
					;;
				"ctrl-s" | "down" | "ctrl-n")
					search_dir=1
					do_search=1
					search_start=$((cur_pos + 1))
					;;
				"bspace")
					if [ $point -gt 0 ];then
						query="${query:0:$((point - 1))}${query:$point}"
						((point--))
						do_search=1
						search_start=$cur_pos
					fi
					;;
				"space")
					query="${query:0:$point} ${query:$point}"
					((point++))
					do_search=1
					search_start=$cur_pos
					;;
				"ctrl-a")
					point=0
					;;
				"ctrl-e")
					point=${#query}
					;;
				"ctrl-b" | "left")
					[ $point -gt 0 ] && ((point--))
					;;
				"ctrl-f" | "right")
					[ $point -lt ${#query} ] && ((point++))
					;;
				"meta-b")
					while [ $point -gt 0 ] && [[ "${query:$((point - 1)):1}" != [[:alnum:]] ]]; do
						((point--))
					done
					while [ $point -gt 0 ] && [[ "${query:$((point - 1)):1}" == [[:alnum:]] ]]; do
						((point--))
					done
					;;
				"meta-f")
					while [ $point -lt ${#query} ] && [[ "${query:$point:1}" != [[:alnum:]] ]]; do
						((point++))
					done
					while [ $point -lt ${#query} ] && [[ "${query:$point:1}" == [[:alnum:]] ]]; do
						((point++))
					done
					;;
				"ctrl-d")
					if [ $point -lt ${#query} ];then
						query="${query:0:$point}${query:$((point + 1))}"
						do_search=1
						search_start=$cur_pos
					fi
					;;
				"ctrl-u")
					if [ $point -gt 0 ];then
						kill_buf="${query:0:$point}"
					fi
					query="${query:$point}"
					point=0
					do_search=1
					search_start=$cur_pos
					;;
				"ctrl-k")
					if [ $point -lt ${#query} ];then
						kill_buf="${query:$point}"
						query="${query:0:$point}"
						do_search=1
						search_start=$cur_pos
					fi
					;;
				"ctrl-w" | "meta-bspace")
					local wstart=$point
					while [ $wstart -gt 0 ] && [ "${query:$((wstart - 1)):1}" = " " ]; do
						((wstart--))
					done
					while [ $wstart -gt 0 ] && [ "${query:$((wstart - 1)):1}" != " " ]; do
						((wstart--))
					done
					if [ $wstart -lt $point ];then
						kill_buf="${query:$wstart:$((point - wstart))}"
						query="${query:0:$wstart}${query:$point}"
						point=$wstart
						do_search=1
						search_start=$cur_pos
					fi
					;;
				"meta-d")
					local wend=$point
					while [ $wend -lt ${#query} ] && [[ "${query:$wend:1}" != [[:alnum:]] ]]; do
						((wend++))
					done
					while [ $wend -lt ${#query} ] && [[ "${query:$wend:1}" == [[:alnum:]] ]]; do
						((wend++))
					done
					if [ $wend -gt $point ];then
						kill_buf="${query:$point:$((wend - point))}"
						query="${query:0:$point}${query:$wend}"
						do_search=1
						search_start=$cur_pos
					fi
					;;
				"ctrl-y")
					if [ -n "$kill_buf" ];then
						query="${query:0:$point}${kill_buf}${query:$point}"
						((point += ${#kill_buf}))
						do_search=1
						search_start=$cur_pos
					fi
					;;
				"ctrl-l")
					printf '\033[2J\033[H'
					cat -n "$enter_dir_file"
					;;
				*)
					if [ ${#key} -eq 1 ] && [[ "$key" != [[:cntrl:]] ]];then
						query="${query:0:$point}$key${query:$point}"
						((point++))
						do_search=1
						search_start=$cur_pos
					fi
					;;
			esac
			if [ $do_search -eq 1 ];then
				local idx=$search_start
				local tried=0 found=-1
				while [ $tried -lt $cnt ]; do
					if [ $idx -lt 0 ];then idx=$((idx + cnt)); fi
					if [ $idx -ge $cnt ];then idx=$((idx - cnt)); fi
					if [[ "${the_dirs[$idx]}" == *"$query"* ]];then
						found=$idx
						break
					fi
					if [ $search_dir -eq 1 ];then
						((idx++))
					else
						((idx--))
					fi
					((tried++))
				done
				if [ $found -ge 0 ];then
					cur_pos=$found
					search_fail=0
				else
					search_fail=1
				fi
			fi
		else
			case "$key" in
				"up" | "-up" | "ctrl-p")
					num_buf=""
					((cur_pos --))
					if [ $cur_pos -lt 0 ];then
						((cur_pos += cnt))
					fi
					;;
				"down"| "-down" | "space" | "ctrl-n")
					num_buf=""
					((cur_pos ++))
					if [ $cur_pos -ge $cnt ];then
						cur_pos=0
					fi
					;;
				[0-9])
					num_buf+="$key"
					;;
				"bspace")
					num_buf="${num_buf%?}"
					;;
				"ctrl-u" | "ctrl-k")
					[ -n "$num_buf" ] && kill_buf="$num_buf"
					num_buf=""
					;;
				"ctrl-y")
					case "$kill_buf" in
						*[!0-9]*) ;;
						*) num_buf+="$kill_buf" ;;
					esac
					;;
				"ctrl-l")
					printf '\033[2J\033[H'
					cat -n "$enter_dir_file"
					;;
				"ctrl-d")
					if [ -z "$num_buf" ];then
						printf '\r\033[K'
						break
					fi
					;;
				"ctrl-r" | "ctrl-s")
					in_search=1
					query=""
					point=0
					num_buf=""
					search_fail=0
					if [ "$key" = "ctrl-s" ];then
						search_dir=1
					else
						search_dir=-1
					fi
					;;
				"enter" | "ENTER")
					if [ -n "$num_buf" ];then
						case "$num_buf" in
							*[!0-9]*)
								printf '\r\033[KBad num: %s\n' "$num_buf"
								num_buf=""
								continue
								;;
						esac
						if [ "$num_buf" -ge 1 ] && [ "$num_buf" -le $cnt ];then
							enter_dir="${the_dirs[num_buf-1]}"
						else
							printf '\r\033[KOut of range: %s (1-%s)\n' "$num_buf" "$cnt"
							num_buf=""
							continue
						fi
					fi
					if [ -d "${enter_dir/\~/${HOME}}" ];then
						printf '\r\033[K\n'
						builtin cd "${enter_dir/\~/${HOME}}"
						break
					else
						printf '\r\033[KNo dir:%s\n' "${enter_dir}"
					fi
					;;
				"q" | "Q" | "ctrl-q")
					printf '\r\033[K'
					break
					;;
				"ctrl-g")
					num_buf=""
					;;
				"esc")
					if [ -n "$num_buf" ];then
						num_buf=""
					else
						printf '\r\033[K'
						break
					fi
					;;
			esac
		fi
	done
	[ -n "$stty_orig" ] && stty "$stty_orig"
	#trap - SIGINT SIGHUP SIGTERM
	trap - SIGHUP SIGTERM
	eval "$nocase_orig"
}

mkdir -p ${HOME}/dev/"${MYUSERNAME}"

function c()
{
	local ef=${HOME}/dev/${MYUSERNAME}/cd_enter_dirs
	: > $ef
	if [ $# -eq 0 ];then
		#cat -n ${HOME}/pwd.mk | sed -e '/^\s*[1-9]*\s*#.*/d'
		#echo "${HOME}" > "$ef"
		cat	${HOME}/pwd.mk | grep -E -v "^#" >> "$ef"
	else
		cat	${HOME}/pwd.mk | grep -i "$*" | grep -E -v "^#" >> "$ef"
	fi
	cat -n "$ef"
	cd_dir_in_file
}

function cd()
{
	local d
	if [ $# -eq 0 ];then
		builtin cd "$@"
	else
		if [ -d "$1" ] || [ "$1" == '-' ];then
			builtin cd "$@"
		else
			if [ $# -eq 1 ];then
				local no_host_dir; no_host_dir=$(echo $1 | \
					sed -e 's#\w*@.*:\(.*\)#\1#')
				if [ -d "${no_host_dir/\~/${HOME}}" ];then
					builtin cd "${no_host_dir/\~/${HOME}}"
				else
					local OLD_IFS=${IFS}
					IFS=$'\n'
					local bn; bn=$(dirname $1)
					if [ -d "${bn}" ] && [ "x${bn}" != 'x.' ];then
						builtin cd ${bn}
					else
						local enter_dir_file=${HOME}/dev/${MYUSERNAME}/cd_enter_dirs
						mkdir -p ${HOME}/dev/"${MYUSERNAME}"
						: > $enter_dir_file
						for d in $(/bin/ls -la | grep -E "^d|^l" | \
							awk '{print $NF}' | grep -i "$1" );
						do
							if [ -d "${d}" ];then
								echo "${d}" >> $enter_dir_file
							fi
						done
						if [ -f "$1" ];then
							echo "$(dirname $1)" >> $enter_dir_file
						fi
						local cnt; cnt=$(cat "$enter_dir_file" | wc -l)
						if [ $cnt -gt 0 ];then
							cat -n "$enter_dir_file"
							cd_dir_in_file
						fi
					fi
					IFS=${OLD_IFS}
				fi
			else
				if [ $# -eq 3 ];then
					if [ $2 == "is" ];then
						echo "cd $3"
						cd "$3"
					fi
				else
					if [ $# -eq 4 ];then
						if [ $2 == "is" ] && [ $3 == "hashed" ];then
							local td; td=$(echo ${a#(*})
							local td; td=$(echo ${td%*)})
							echo "cd ${td}"
							if [ -d "${td}" ];then
								builtin cd "${td}"
							else
								builtin cd "$(dirname "${td}")"
							fi
						fi
					else
						builtin cd "$@"
					fi
				fi
			fi
	fi
fi
}

function cdt()
{
	cd /tmp/t
}

function ci()
{
	local productDir=out/target/product/
	local SAVE_OLDPWD=""
	if [ -d "arch/arm/boot" ];then
		SAVE_OLDPWD="$(pwd)"
		echo "arch/arm/boot"
		cd "arch/arm/boot" || return
	else
		if [ -d out/debug/target/product/ ];then
			#if [ $productDir -ot out/debug/target/product/ ];then
				#productDir=out/debug/target/product/
			#fi
			productDir=out/debug/target/product/
		fi
		if [ -d "$productDir" ];then
			SAVE_OLDPWD="$(pwd)"
			cd $productDir || return
			local recent_productDir; recent_productDir=$(ls -latr | tail -n 1 |awk '{print $NF}');
			cd "${recent_productDir}" || return
			echo $productDir/"${recent_productDir}"
		fi
	fi
	if [ -n "$SAVE_OLDPWD" ];then
		OLDPWD=$(echo $SAVE_OLDPWD)
	fi
}

function cr()
{
	local is_root_dir=0;

	function is_project_root_dir()
	{
		local ANDROIDENVSETUP=build/core/envsetup.mk;
		local KERNELCONFIGDIR=arch/arm/configs;
		let is_root_dir=0
		if [ -f ${ANDROIDENVSETUP} ] || \
		   [ "$(pwd)" == "${HOME}" ] || \
		   [ "$(pwd)" == "/" ] || \
		   ([ -d $KERNELCONFIGDIR ] && [ ! -f ../${ANDROIDENVSETUP} ]) || \
		   ([ -d '.git' ] && [ ! -f ../${ANDROIDENVSETUP} ]) || \
		   ([ -d '.repo' ] && [ ! -f ../${ANDROIDENVSETUP} ]) || \
		   ( [ -f .project ] && [ -f project.properties ] ) || \
		   ( [ -d board ] && [ -d arch ] && [ -d drivers ] );then
			let is_root_dir=1
		fi
		return $is_root_dir;
	}
	if [ -n "$OLDPWD" ];then
		local SAVE_OLDPWD="$OLDPWD"
	fi
	PWD=$(/bin/pwd);
	local HERE="$PWD";
	local T=;
	is_project_root_dir
	while [ $is_root_dir != 1 ] && [ "$PWD" != "/" ];
	do
		builtin cd .. > /dev/null || return;
		T=$(env PWD= /bin/pwd);
		is_project_root_dir
	done;
	is_project_root_dir
	cd "$HERE" > /dev/null || return;
	if [ $is_root_dir == 1 ] && [ "x$T" != "x" ]; then
		echo "$HERE => $T";
		cd "$T" || return;
	else
		if [ -n "$SAVE_OLDPWD" ];then
			OLDPWD=$(echo $SAVE_OLDPWD)
		fi
	fi;
	unset is_project_root_dir
}

function crm()
{
	local is_root_dir=0;

	function is_project_root_dir()
	{
		local ANDROIDENVSETUP=build/core/envsetup.mk;
		local KERNELCONFIGDIR=arch/arm/configs;
		let is_root_dir=0
		if [ -e Android.mk ] || [ -e Makefile ] || [ -e makefile ] ||
		   [ "$(pwd)" == "${HOME}" ] || [ "$(pwd)" == "/" ];then
			let is_root_dir=1
		fi
		return $is_root_dir;
	}
	if [ -n "$OLDPWD" ];then
		local SAVE_OLDPWD="$OLDPWD"
	fi
	PWD=$(/bin/pwd);
	local HERE="$PWD";
	local T=;
	is_project_root_dir
	while [ $is_root_dir != 1 ] && [ "$PWD" != "/" ];
	do
		cd .. > /dev/null;
		T=$(env PWD= /bin/pwd);
		is_project_root_dir
	done;
	is_project_root_dir
	cd "$HERE" > /dev/null || return;
	if [ $is_root_dir == 1 ] && [ "x$T" != "x" ]; then
		echo "$HERE => $T";
		cd "$T" || return;
	else
		echo "$HERE";
		if [ -n "$SAVE_OLDPWD" ];then
			OLDPWD=$(echo $SAVE_OLDPWD)
		fi
	fi;
	unset is_project_root_dir
}

function crr()
{
	local is_root_dir=0;

	function is_project_root_dir()
	{
		local ANDROIDENVSETUP=build/core/envsetup.mk;
		local KERNELCONFIGDIR=arch/arm/configs;
		let is_root_dir=0
		if [ -f $ANDROIDENVSETUP ] || \
		   [ -d '.repo' ] || [ -d '.git' ] || \
		   [ -d $KERNELCONFIGDIR ] || \
		   [ "$(pwd)" == "${HOME}" ] || \
		   [ "$(pwd)" == "/" ] || \
		   ( [ -f .project ] && [ -f project.properties ] ) || \
		   ( [ -d board ] && [ -d arch ] && [ -d drivers ] );then
			let is_root_dir=1
		fi
		return $is_root_dir;
	}
	#if [ -n "$T" ]; then
		#echo "auto change to TOP dir: $T"
		#cd "$T";
		#return 0;
	#fi
	if [ -n "$OLDPWD" ];then
		local SAVE_OLDPWD="$OLDPWD"
	fi
	PWD=$(/bin/pwd);
	local HERE="$PWD";
	local T=;
	is_project_root_dir
	while [ $is_root_dir != 1 ] && [ "$PWD" != "/" ];
	do
		cd .. > /dev/null;
		T=$(env PWD= /bin/pwd);
		is_project_root_dir
	done;
	is_project_root_dir
	cd "$HERE" > /dev/null || return;
	if [ $is_root_dir == 1 ] && [ "x$T" != "x" ]; then
		echo "$HERE => $T";
		cd "$T" || return;
	else
		if [ -n "$SAVE_OLDPWD" ];then
			OLDPWD=$(echo $SAVE_OLDPWD)
		fi
	fi;
	unset is_project_root_dir
}

function dlb()
{
	local enter_dir_file=${HOME}/dev/${MYUSERNAME}/cd_enter_dirs
	local kfb_samba_dir="/home/karlzheng/kfb"
	local dir_prefix="$kfb_samba_dir/DailyBuild/DailyBuildM0"
	local dir3x=(
	"${dir_prefix}3X/app/IceCreamSandwich/eng"
	"${dir_prefix}3X/app/IceCreamSandwich/user"
	"${dir_prefix}3X/app/JellyBean/user"
	"${dir_prefix}3X/app/JellyBean/eng"
	)
	local dir40=(
	"${dir_prefix}40/app/IceCreamSandwich/user"
	"${dir_prefix}40/app/IceCreamSandwich/eng"
	"${dir_prefix}40/app/JellyBean/user"
	"${dir_prefix}40/app/JellyBean/eng"
	)
	local -a buid_dirs=()
	local machine=( "3x" "40" )

	while [ $# -gt 0 ] ; do
			case "$1" in
			3x) machine=("3x"); shift ;;
			40) machine=("40"); shift ;;
			*)	break ;;
			esac
	done
	for i in "${machine[@]}"; do
		case "$i" in
			3x) buid_dirs+=( "${dir3x[@]}" ) ;;
			40) buid_dirs+=( "${dir40[@]}" ) ;;
		esac
	done
	#echo ${buid_dirs[*]}
	for i in "${buid_dirs[@]}"; do
		if [ -d "$i" ];then
			if [ "x$LANG" == "xC" ];then
				local recent_dirs; recent_dirs=$(echo "$(ls -lt "$i" | awk '{print $9}'\
					| grep -E -v '^\.' | sed -n '2,3p')" | tac )
			else
				local recent_dirs; recent_dirs=$(echo "$(ls -lt "$i" | awk '{print $8}'\
					| grep -E -v '^\.' | sed -n '2,3p')" | tac )
			fi
			for j in ${recent_dirs};
			do
				echo -e "$i/$j" | tee -a ${enter_dir_file}
			done
		fi
	done

	tac ${enter_dir_file} > ${enter_dir_file}.$$.file
	/bin/mv	 ${enter_dir_file}.$$.file ${enter_dir_file}
	echo ""

	cd_dir_in_file
}

function ajavapath()
{
	local WHICH_JAVA; WHICH_JAVA=$(which java)

	if [ "x${WHICH_JAVA}" == "x" ];then
		return
	fi

	if [ -h ${WHICH_JAVA} ];then
		local JAVA_BIN_PATH; JAVA_BIN_PATH="$(dirname "$(readlink ${WHICH_JAVA})")"
	else
		local JAVA_BIN_PATH; JAVA_BIN_PATH="$(dirname ${WHICH_JAVA})"
	fi

	if [ "x${JAVA_BIN_PATH}" != "x" ];then
		export PATH=${JAVA_BIN_PATH}:${PATH}:
	fi

	if [ ${OS} == "OSX" ];then
		export JAVA_HOME; JAVA_HOME=$(java_home 2>/dev/null)
	else
		local JAVA_BIN_PATH; JAVA_BIN_PATH="$(dirname "$(readlink -f ${WHICH_JAVA})")"
		if [ -f java ];then
			JAVA_BIN_PATH="$(pwd)"
		else
			if [ -f bin/java ];then
				JAVA_BIN_PATH="$(pwd)/bin"
			fi
		fi
		local JAVA_PATH="${JAVA_BIN_PATH}/.."
		export JAVA_HOME="${JAVA_PATH}/"
	fi
}

function p()
{
	pwd
}

function pa()
{
		touch ${HOME}/pwd.mk
		grep -q "^$(pwd)$" ${HOME}/pwd.mk
		if [ $? != 0 ]; then
				pwd | sed -e "s#^${HOME}#~#" >> ${HOME}/pwd.mk
				awk '!a[$0]++' ${HOME}/pwd.mk > ${HOME}/$$.pwd.mk
				#cat $$.pwd.mk | sort > ${HOME}/pwd.mk
				#rm $$.pwd.mk
				/bin/mv ${HOME}/$$.pwd.mk ${HOME}/pwd.mk
		else
				echo "$(pwd) has already in ${HOME}/pwd.mk"
		fi
}

function ed()
{
	export TIME_STYLE=long-iso
	if [ ${OS} == "OSX" ];then
				local recent_dir
		# shellcheck disable=SC2010
		recent_dir=$(echo "$(ls -lt | grep "^d" | awk '{print $9}' |\
			grep -E -v '^\.' | sed -n '1,1p')" | tac )
	else
				local recent_dir
		# shellcheck disable=SC2010
		recent_dir=$(echo "$(ls -lt | grep "^d" | awk '{print $8}' |\
			grep -E -v '^\.' | sed -n '1,1p')" | tac )
	fi
	echo cd ${recent_dir}
	cd ${recent_dir}
}
