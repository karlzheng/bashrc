# zsh port of mycommon.sh
function readEnsureKey()
{
	read "c?""are you sure want do: $*"
	if [ "x${c}" == "xy" ] || [ "x${c}" == "xY" ] || [ "x${c}" == "x" ];then
		return 0
	else
		return 1
	fi
}

__zsh_history()
{
	if [ $# -eq 0 ];then
		builtin history 0
	elif [[ "$1" == <-> ]] && [ $# -eq 1 ];then
		builtin history 0 | tail -n "$1"
	elif [ "$1" = "-n" ];then
		shift
		fc -R "${HISTFILE}" "$@"
	else
		builtin history "$@"
	fi
}
