#!/usr/bin/env zsh
# AC-21: startup and latency budgets (spec D-12), measured in a sandbox HOME rendered from
# this source with the tool integrations generated, never in the real HOME (D-2).
#
# Usage: zsh tests/zsh/bench.zsh [--check] [--record] [--iters N]
#   --check   exit non-zero on a budget miss, a has_* flag of 0, or a >20% regression
#             over tests/zsh/bench-baseline.<os>
#   --record  write this run's medians as that baseline
# Report: $BENCH_OUT/bench-<sha>.txt (default ~/Documents/analysis/chezmoi).
# Needs zsh-bench in ~/.cache/zsh-bench and hyperfine (mise).
source ${0:A:h}/lib.zsh

local -i check=0 record=0 iters=16
while (( $# )); do
  case $1 in
    --check) check=1 ;;
    --record) record=1 ;;
    --iters) iters=$2; shift ;;
    *) print -ru2 -- "bench: unknown option $1"; exit 2 ;;
  esac
  shift
done

typeset -g ZB=$HOME/.cache/zsh-bench/zsh-bench
typeset -g HF=$(mise which hyperfine 2>/dev/null)
[[ -x $ZB ]] || { print -ru2 -- "bench: zsh-bench missing: git clone https://github.com/romkatv/zsh-bench ~/.cache/zsh-bench"; exit 2 }
[[ -x $HF ]] || { print -ru2 -- "bench: hyperfine missing: mise use -g hyperfine"; exit 2 }

# Hard budgets and aspirational targets, ms (D-12, re-baselined in R-4).
local -A budget=(first_prompt_lag_ms 40 first_command_lag_ms 250 command_lag_ms 14 input_lag_ms 5 zsh_c_true_ms 8)
local -A target=(first_prompt_lag_ms 20 first_command_lag_ms 50 command_lag_ms 15 input_lag_ms 5 zsh_c_true_ms 8)
local -a flags=(has_compsys has_syntax_highlighting has_autosuggestions has_git_prompt)
local baseline=$T_DIR/bench-baseline.${OSTYPE%%[0-9.]*}

# Lower median; sort -g, since zsh's (n) misorders decimals (19.101 vs 19.98).
median() { local -a s=(${(f)"$(print -rl -- $@ | sort -g)"}); print -r -- $s[(( ($#s + 1) / 2 ))] }

sb_render >/dev/null
sb_vendors || exit 2
sb_zcompile >/dev/null || { print -ru2 -- "bench: zcompile failed"; exit 2 }

# zsh-bench --raw prints name=( v1 v2 ... ); the sandbox HOME makes it load the sandbox
# .zshenv/.zshrc. It builds its own git repo (--git yes) to cd into.
local raw
raw=$(cd $SB && sb_env SHELL=/bin/zsh -- $ZB --iters $iters --git yes --raw) \
  || { print -ru2 -- "bench: zsh-bench failed"; exit 2 }
local -A med
local l name
for l in ${(f)raw}; do
  [[ $l == (#b)([a-z_]##)=\(\ (*)\ \) ]] || continue
  med[$match[1]]=$(median ${=match[2]})
done
local hf_json=$SB/hf.json
sb_env -- $HF -N --warmup 3 --runs 30 --export-json $hf_json 'zsh -c true' >/dev/null \
  || { print -ru2 -- "bench: hyperfine failed"; exit 2 }
# hyperfine 1.x exports .times; 2.x exports .measurements.
med[zsh_c_true_ms]=$(median $(jq -r '.results[0] | (.times // [.measurements[].time_wall_clock.value])[]
  | . * 1000000 | round / 1000' $hf_json))

local -i fails=0
local -a report=("# zsh bench @ $(git -C $REPO rev-parse --short HEAD)$([[ -n $(git -C $REPO status --porcelain) ]] && print -- -dirty) · $(date -u +%FT%TZ) · iters $iters · $OSTYPE")
for name in $flags; do
  report+="$name=${med[$name]-missing}"
  [[ ${med[$name]-} == 1 ]] || { (( ++fails )); report+="  FAIL: $name must be 1" }
done
local -A base
if [[ -r $baseline ]]; then
  for l in ${(f)"$(<$baseline)"}; do base[${l%%=*}]=${l#*=}; done
elif (( check && ! record )); then
  (( ++fails )); report+="FAIL: no baseline ${baseline#$REPO/}; record one with --record"
fi
report+=$'\n'"metric                 median   budget   target   baseline"
for name in first_prompt_lag_ms first_command_lag_ms command_lag_ms input_lag_ms zsh_c_true_ms; do
  local v=${med[$name]-} verdict=ok
  if [[ -z $v ]]; then verdict="FAIL missing"
  elif (( v > budget[$name] )); then verdict="FAIL over budget"
  elif [[ -n ${base[$name]-} ]] && (( v > base[$name] * 1.2 )); then verdict="FAIL >20% over baseline"
  elif (( v > target[$name] )); then verdict="ok (over target)"
  fi
  [[ $verdict == FAIL* ]] && (( ++fails ))
  report+=$(printf '%-22s %7s  %7s  %7s  %9s   %s' $name "${v:--}" $budget[$name] $target[$name] "${base[$name]:--}" $verdict)
done

local out_dir=${BENCH_OUT:-$HOME/Documents/analysis/chezmoi}
mkdir -p $out_dir
local out=$out_dir/bench-$(git -C $REPO rev-parse --short HEAD).txt
print -rl -- $report "" "## raw" $raw | tee $out
print -r -- "# report: $out"

if (( record )); then
  for name in ${(k)budget}; do print -r -- "$name=${med[$name]}"; done | sort >| $baseline
  print -r -- "# baseline written: $baseline"
fi
(( check )) || exit 0
(( fails == 0 ))
