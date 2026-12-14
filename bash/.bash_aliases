#!/bin/bash

# Alias & function definitions.
# See /usr/share/doc/bash-doc/examples in the bash-doc package.

# Record the start time (in seconds since epoch)
__BASH_ALIASES_START_TIME__=$(date +%s)

########################################################################################################################
# Default aliases
########################################################################################################################

# Enable color support of ls and also add handy aliases
if [ -x /usr/bin/dircolors ]; then
	if [ -r ~/.dircolors ]; then
		eval "$(dircolors -b ~/.dircolors)"
	else
		eval "$(dircolors -b)"
	fi
	alias ls='ls --color=auto'
	alias grep='grep --color=auto'
	alias fgrep='fgrep --color=auto'
	alias egrep='egrep --color=auto'
else
	log_warn "'dircolors' not found - can't define colored aliases for 'ls' & the 'grep'-family."
fi

# Add human readable file sizes & sort by byte-order (LC_ALL=C; e.g. hidden things first)
# See https://stackoverflow.com/a/30027660/5202331
alias la='LC_ALL=C ls --almost-all --group-directories-first --human-readable'
alias l='la --classify -1'
alias ll='l -l'

# Add an "alert" alias for long running commands.  Use like so:
#   sleep 10; alert
alias alert='notify-send --urgency=low -i "$([ $? = 0 ] && echo terminal || echo error)" "$(history|tail -n1|sed -e '\''s/^\s*[0-9]\+\s*//;s/[;&|]\s*alert$//'\'')"'

########################################################################################################################
# Misc aliases
########################################################################################################################

# Check if a command exists
# First input: Name of the command to check
# Return: true if the command exists
function is_command() {
	[[ $(type -t "$1") ]]
}

# Print env variables sorted by name
alias envsrt='env | sort'

# Show tree of current directory (folders only)
alias dirtree='ls --recursive . | grep ":$" | sed -e "s/:$//" -e "s/[^\/]*\//|  /g" -e "s/|  \([^|]\)/|–– \1/g"'

# Show path, one directory per line
alias lspath='echo $PATH | tr ":" "\n"'

# Search for all occurrences of a string in all files
alias findstr='grep --ignore-case --recursive --files-with-matches'

# Syntax-highlighted (and therefore cooler) cat
if is_command pygmentize; then
	alias dog='pygmentize -g'
else
	log_warn "'pygmentize' not found - can't define alias 'dog'."
fi

# Show the current date in ISO 8601 format (UTC)
alias now='date -u +"%Y-%m-%dT%H:%M:%S.%7N%:z"'

# Unalias winget if it exists, to avoid issues with parsing its output in functions like is_winget_package
if is_command winget; then
	log_debug "Unaliasing 'winget' (from winpty winget.exe to winget.exe) to avoid issues with output parsing (might break functionality in WSL)."
	alias winget='winget.exe'
fi

# Always create parents
alias mkdir='mkdir --parents'

# Simple connectivity test
alias pingw='ping -t www.web.de'

# Delete directories with content - YOLO!
alias rmd='rm -rf'

# Prek run all files
if is_command prek; then
	alias pra='prek run --all-files'
	if is_command uv; then
		alias prat='prek run --all-files && uvpt'
	else
		log_warn "'uv' not found - can't define alias 'prat'."
	fi
else
	log_warn "'prek' not found - can't define alias 'pra'."
fi

# uv-run pytest
if is_command uv; then
	alias uvpt='uv run pytest'
else
	log_warn "'uv' not found - can't define alias 'uvpt'."
fi

########################################################################################################################
# Functions to help us manage paths
########################################################################################################################
# Checks if a given entity is already on a path variable
# First input: Name of the entity to be checked against the path variable
# Second input: Name of the path variable to check (default: PATH)
# Return: true if the entity existed on the path variable
function is_on_path() {
	local PATHVARIABLE=${2:-PATH}
	[[ :${!PATHVARIABLE}: == *:"$1":* ]] # Returns true if it's on the path
}

# First input: Name of the entity to be removed from the path variable
# Second input: Name of the path variable to be modified (default: PATH)
# Return: true if the entity existed on the path variable & has been removed
function remove_from_path() {
	if is_on_path "$1"; then
		local IFS=':'
		local NEWPATH
		local DIR
		local PATHVARIABLE=${2:-PATH}
		for DIR in ${!PATHVARIABLE}; do
			if [[ $DIR != "$1" ]]; then
				NEWPATH=${NEWPATH:+$NEWPATH:}$DIR
			fi
		done
		export "$PATHVARIABLE"="$NEWPATH"
		true
	else
		false
	fi
}

# First input: Name of a directory or file to be added to the front of a path variable
#              If this is not a dir/file, nothing will be done!
# Second input: Name of the path variable to be modified (default: PATH)
# Return: true if the dir/file has been added
# Example: prepend_to_path "newpath" MANPATH
function prepend_to_path() {
	local PATH_VARIABLE=${2:-PATH}
	if [[ -d $1 ]] || [[ -f $1 ]]; then # Directory or file
		log_debug "prepend_to_path: Adding '$1' to \$$PATH_VARIABLE."
		remove_from_path "$1" "$PATH_VARIABLE"
		export "$PATH_VARIABLE"="$1${!PATH_VARIABLE:+:${!PATH_VARIABLE}}"
		true
	else
		if [[ -n $DEBUG_BASH_SCRIPTS && $DEBUG_BASH_SCRIPTS -eq 1 ]]; then
			log_warn "prepend_to_path: can't add '$1' to \$$PATH_VARIABLE: Not a path or directory."
		fi
		false
	fi
}

# Deduplicate entries in a path variable
# First input: Name of the path variable to be deduplicated (default: PATH)
# Return: none
# Example: deduplicate_path PATH
function deduplicate_path() {
	local PATHVARIABLE=${1:-PATH}
	local IFS=':'
	local NEWPATH
	local DIR
	for DIR in ${!PATHVARIABLE}; do
		if [[ $NEWPATH != *:"$DIR":* && $NEWPATH != "$DIR":* && $NEWPATH != *:"$DIR" && $NEWPATH != "$DIR" ]]; then
			NEWPATH=${NEWPATH:+$NEWPATH:}$DIR
		else
			log_debug "deduplicate_path: Removing duplicate entry '$DIR' from \$$PATHVARIABLE."
		fi
	done
	export "$PATHVARIABLE"="$NEWPATH"
}

########################################################################################################################
# OS checks
########################################################################################################################

# Checks we are running on Linux
# Return: 0 if on Linux, non-zero otherwise
function is_linux() {
	[[ "$(uname)" == "Linux" ]]
}

# Checks we are running on Windows
# Return: 0 if on Windows, non-zero otherwise
function is_windows() {
	[[ "$(uname)" == MINGW* || "$(uname)" == MSYS* ]]
}

if ! is_linux && ! is_windows; then
	log_error "Running on an unknown operating system."
fi

# Checks if a package is installed via winget
# First input: command to check with `winget list --command cmd` (e.g., "uv")
# Return: 0 if winget is available and the package (partially) matches an installed package, non-zero otherwise
function is_winget_package() {
	# Need to call winget.exe to avoid using a possible alias that wraps it via winpty (e.g. for WSL), which would break
	# the output parsing
	is_command winget.exe && winget.exe list --command "$1" &>/dev/null
}

########################################################################################################################
# Git
########################################################################################################################

# Highlight git branches based on Starship config
if is_command starship; then
	log_debug "Using Starship."
	eval "$(starship init bash)" # Assume git bash for windows
	if is_linux; then
		log_debug "Setting PYTHONIOENCODING to utf8."
		export PYTHONIOENCODING=utf8
	fi
elif source_if_exists "$XDG_CONFIG_HOME"/bash/git-prompt.sh true || source_if_exists "$HOME"/.config/bash/git-prompt.sh true; then
	log_debug "Using git-prompt.sh for git branch highlighting."
fi

if is_command gh; then
	# List repos where the current user has admin permission (i.e. can act on them).
	# Output: one repo per line as `<full_name>\t<html_url>`, sorted & deduplicated.
	function my_repos() {
		gh api --method GET --paginate user/repos \
			-f affiliation=owner,collaborator,organization_member -f per_page=100 \
			--jq '.[] | select(.permissions.admin == true) | "\(.full_name)\t\(.html_url)"' |
			sort -u
	}

	# Show admin repos as `<full_name> <html_url>`.
	alias myrepos="my_repos | column -t -s \$'\t'"

	# Colorize the highest-severity word in the last column of an aligned table,
	# read from stdin. ANSI escapes are zero-width, so applying them AFTER column
	# alignment keeps the columns lined up. Anchored to end-of-line to avoid
	# recoloring repo names/URLs that happen to contain "high"/"low"/etc.
	#   yellow: low | orange: medium | red: high & critical
	function __colorize_severity() {
		local red=$'\033[31m' orange=$'\033[38;5;208m' yellow=$'\033[33m' reset=$'\033[0m'
		sed -E \
			-e "s/\b(critical|high)\b[[:space:]]*$/${red}\1${reset}/I" \
			-e "s/\b(medium)\b[[:space:]]*$/${orange}\1${reset}/I" \
			-e "s/\b(low)\b[[:space:]]*$/${yellow}\1${reset}/I"
	}

	# List admin repos, enriched with open PR count and open Dependabot alert stats.
	# Output (tab-separated): full_name, html_url, open_prs, open_alerts, highest_severity
	# Repos without Dependabot enabled (403/404) report 0 alerts and "-" severity.
	# By default only repos with open PRs and/or alerts are shown; pass -a/--all to
	# list every admin repo.
	function github_alerts() {
		local show_all=0
		while (($#)); do
			case $1 in
			-a | --all) show_all=1 ;;
			*)
				log_error "github_alerts: unknown argument '$1' (usage: github_alerts [-a|--all])"
				return 2
				;;
			esac
			shift
		done

		local -a repos
		mapfile -t repos < <(my_repos)

		local total=${#repos[@]}
		if ((total == 0)); then
			log_warn "No admin repos found (is 'gh' authenticated? Try 'gh auth status')."
			return 1
		fi

		local name url prs severities count highest rank i=0
		while IFS=$'\t' read -r name url; do
			((i++))
			printf '\rScanning %d/%d: %-50s' "$i" "$total" "$name" >&2

			# Open PRs: the Search API returns the total directly (one cheap call).
			# No leading "/" on the endpoint to avoid Git Bash (MSYS) rewriting it as filepath.
			prs=$(gh api --method GET search/issues \
				-f q="repo:$name is:pr is:open" --jq '.total_count' 2>/dev/null) || prs=0
			[[ -z $prs ]] && prs=0

			# Open Dependabot alerts. Repos without Dependabot return a non-2xx
			# status (e.g. 403/404), so treat a non-zero exit as "no alerts".
			severities=$(gh api --paginate \
				"/repos/$name/dependabot/alerts?state=open&per_page=100" \
				--jq '.[].security_advisory.severity' 2>/dev/null) || severities=""
			count=$(printf '%s' "$severities" | grep -c .)
			highest="-"
			if ((count > 0)); then
				# Pick the highest severity present (not the first one the API returns).
				for rank in critical high medium low; do
					if grep -qix -- "$rank" <<<"$severities"; then
						highest=$rank
						break
					fi
				done
			fi

			# Only emit repos that have open PRs and/or open Dependabot alerts,
			# unless -a/--all was requested.
			((show_all || prs > 0 || count > 0)) || continue

			printf '%s\t%s\t%s\t%s\t%s\n' "$name" "$url" "$prs" "$count" "$highest"
		done < <(printf '%s\n' "${repos[@]}")
		printf '\r%-70s\r' '' >&2 # Clear the progress line.
	}

	# Show GitHub Alerts & open PRs as table with the highest severity color-coded.
	# Forwards flags (e.g. -a/--all) to github_alerts.
	function ghalerts() {
		{
			printf 'REPO\tURL\tPRS\tALERTS\tHIGHEST\n'
			github_alerts "$@"
		} | column -t -s $'\t' | __colorize_severity
	}
else
	log_warn "'gh' command not found - can't define alias 'myrepos' and supporting function."
fi

########################################################################################################################
# Local bin paths
########################################################################################################################
# Pyenv
export PYENV_DIR="$HOME/.pyenv"
if is_windows; then
	# WINDOWS: Use pyenv-win
	export PYENV_HOME="$PYENV_DIR/pyenv-win"
	if [[ -d $PYENV_HOME ]]; then
		export PYENV_ROOT=$PYENV_HOME
		export PYENV=$PYENV_HOME
		prepend_to_path "$PYENV_HOME/bin"
		prepend_to_path "$PYENV_HOME/shims"
	else
		unset PYENV_DIR PYENV_HOME
	fi
elif is_linux; then
	# LINUX: Use native pyenv
	export PYENV_HOME="$PYENV_DIR"
	if [[ -d $PYENV_HOME ]]; then
		prepend_to_path "$PYENV_HOME/bin"
		eval "$(pyenv init -)"
		eval "$(pyenv virtualenv-init -)"
	else
		unset PYENV_DIR PYENV_HOME
	fi
fi

# Poetry
if is_linux; then
	export POETRY_HOME="$HOME/.poetry"
	if [[ -d $POETRY_HOME ]]; then
		prepend_to_path "$POETRY_HOME/bin"
	else
		unset POETRY_HOME
	fi
fi

# LINUX: User-specific bin path
if is_linux; then
	prepend_to_path "$HOME/.local/bin"
fi

# ADR-tools
export ADR_HOME="$HOME/.adr-tools"
if [[ -d $ADR_HOME ]]; then
	prepend_to_path "$ADR_HOME/src"
else
	unset ADR_HOME
fi

########################################################################################################################
# Completions
########################################################################################################################

export BASH_COMPLETION_FOLDER="$HOME/.bash_completion.d"

# Update bash completions for installed binaries
# Will create the BASH_COMPLETION_FOLDER if it doesn't exist yet
function add_completions() {
	# Make sure the folder exists, i.e. in case it was deleted after sourcing this script
	if [ ! -d "$BASH_COMPLETION_FOLDER" ]; then
		log_info "Creating new bash-completion folder at '$BASH_COMPLETION_FOLDER'"
		mkdir --parents --verbose "$BASH_COMPLETION_FOLDER"
	fi

	# Define commands with their corresponding completion commands
	declare -A completion_commands=(
		["adr"]="cat $ADR_HOME/autocomplete/adr"
		["complexipy"]="complexipy --show-completion bash"
		["gh"]="gh completion -s bash"
		["pip"]="pip completion --bash"
		["pipx"]="register-python-argcomplete pipx"
		["poetry"]="poetry completions bash"
		["prek"]="COMPLETE=bash prek"
		["rumdl"]="rumdl completions bash"
		["starship"]="starship completions bash"
		["uv"]="uv generate-shell-completion bash"
	)

	# Add completions if command exists & source them
	local cmd
	local completion_cmd
	local completion_file
	for cmd in "${!completion_commands[@]}"; do
		if is_command "$cmd"; then
			log_info "Create completions for '$cmd'"
			completion_file="$BASH_COMPLETION_FOLDER/$cmd.bash-completion"
			completion_cmd="${completion_commands[$cmd]}"
			log_debug "'$cmd' will be created via '$completion_cmd > $completion_file'"
			if eval "$completion_cmd" >"$completion_file"; then
				log_debug "Sourcing completion file for '$cmd'"
				# shellcheck source=/dev/null
				source "$completion_file"
			else
				log_warn "Failed to generate completions for '$cmd'"
			fi
		fi
	done
}

# Make sure completions are added when the file is sourced and the completions folder doesn't exist yet
if [ ! -d "$BASH_COMPLETION_FOLDER" ]; then
	add_completions
fi

########################################################################################################################
# Update functions
########################################################################################################################

# Execute a command and print it as a header
# First input: Command to execute
function __run_with_header() {
	local cmd=$1
	local header
	header=${cmd^^} # Make uppercase for better visibility
	printf "\n[%s]\n" "$header"
	eval "$cmd"
}

function updateTools() {
	local cmd

	# Update commands that can be installed via winget on Windows or via dedicated installer
	declare -A upgrade_commands=(
		["claude"]="update"
		["uv"]="self update"
	)
	for cmd in "${!upgrade_commands[@]}"; do
		if is_command "$cmd" && ! is_winget_package "$cmd"; then
			__run_with_header "$cmd ${upgrade_commands[$cmd]}"
		fi
	done

	# Update things within a tooling ecosystem
	declare -A upgrade_commands=(
		["gh"]="extension upgrade --all"
		["pipx"]="upgrade-all"
		["rustup"]="update"
		["uv"]="tool upgrade --all"
	)
	for cmd in "${!upgrade_commands[@]}"; do
		if is_command "$cmd"; then
			__run_with_header "$cmd ${upgrade_commands[$cmd]}"
		fi
	done

	if is_command npm; then
		__run_with_header "npm update --global"
		# 'npm update' skips major versions - list remaining outdated packages to upgrade manually if desired
		npm outdated --global || true # don't exit 1 if anything is outdated
	fi
}

function updateRepos() {
	local cmd="gittyup"
	if is_command $cmd; then
		declare -A repo_dirs=(
			["all repos under ~/Git"]="$HOME/Git"
			["pyenv"]="$PYENV_DIR"
			["adr-tools"]="$ADR_HOME"
		)
		local repo_dir_name
		local repo_dir
		for repo_dir_name in "${!repo_dirs[@]}"; do
			repo_dir="${repo_dirs[$repo_dir_name]}"
			if [[ -d "$repo_dir" ]]; then
				$cmd --ignore-all-changes --sync "$repo_dir"
			else
				log_debug "Can't update repository for $repo_dir_name - $repo_dir does not exist."
			fi
		done
	else
		log_warn "'$cmd' command not found - can't update git repositories. Please install it via 'uv tool install $cmd' or update your git repos manually."
	fi
}

function updateAll {
	if is_windows; then
		# winget-based upgrade on Windows
		printf "\n[WINGET UPGRADE --ALL]\n"
		winget upgrade --all
	elif is_linux; then
		# apt-based upgrade on Linux
		printf "\n[APT UPDATE]\n"
		sudo apt update -y
		echo '[APT UPGRADE]'
		sudo apt upgrade -y
		echo '[APT AUTOCLEAN]'
		sudo apt autoclean -y
		echo '[APT AUTOREMOVE]'
		sudo apt autoremove -y
	fi

	updateTools     # Update all installed tools
	updateRepos     # Update git repositories
	add_completions # Update bash completions for all installed binaries
}

log_done __BASH_ALIASES_START_TIME__
unset __BASH_ALIASES_START_TIME__
