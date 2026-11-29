#!/usr/bin/env bash
# Run only inside a dedicated Linux experiment network namespace/container.
# This intentionally refuses the host network namespace.
set -euo pipefail
if [[ $(uname -s) != Linux ]]; then echo 'Linux network namespace required' >&2; exit 1; fi
if [[ $(readlink /proc/self/ns/net) == $(readlink /proc/1/ns/net) ]]; then
  echo 'Refusing the PID 1 network namespace; use ip netns exec in an isolated test host.' >&2; exit 1
fi
interface=${1:?interface required}; action=${2:?apply or clear}
[[ $interface =~ ^[a-zA-Z0-9_.:-]+$ ]] || exit 2
if [[ $action == clear ]]; then tc qdisc del dev "$interface" root; exit; fi
[[ $action == apply ]] || exit 2
rtt=${3:?RTT ms}; jitter=${4:?jitter ms}; loss=${5:?loss percent}; bandwidth=${6:?kbps}; seed=${7:?seed}
for v in "$rtt" "$jitter" "$loss" "$bandwidth" "$seed"; do [[ $v =~ ^[0-9]+$ ]] || exit 2; done
(( loss <= 100 && bandwidth > 0 && seed > 0 )) || exit 2
# Apply half the target RTT to each direction; invoke this in BOTH endpoint
# namespaces. Jitter here is the per-direction parameter, not total RTT jitter.
tc qdisc replace dev "$interface" root netem delay "$((rtt / 2))ms" "${jitter}ms" loss random "${loss}%" rate "${bandwidth}kbit" seed "$seed"
tc -s qdisc show dev "$interface"
