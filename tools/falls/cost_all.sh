#!/bin/zsh
# what falls cost in the release template: ten on the plaza, then every thirteenth of the 653 places.  cost_all.sh NAME (a copy of snap.sh)
cd ${0:h}/../..
V=$1; zsh tools/falls/cost.sh work/falls2/g/$V --falls 10 2>&1 | grep -v "^   at\|WARN\|ObjectDB" | tail -8 | cut -c1-240
zsh tools/falls/cost.sh work/falls2/g/$V --spots 13 --show 12 2>&1 | grep -v "^   at\|WARN\|ObjectDB" | tail -14 | cut -c1-100
