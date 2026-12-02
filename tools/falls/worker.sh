#!/bin/zsh
# one turn at the gate for several jobs, one after the other: worker.sh [SECONDS]   takes work/falls2/q/*.sh in order of their names until
# there are none (waits 60 s for another) or SECONDS (default 1150) are over; what each said is in work/falls2/qdone/NAME.out
cd ${0:h}/../..
Q=work/falls2/q; D=work/falls2/qdone; T0=$SECONDS; MOST=${1:-1150}; idle=0
while (( SECONDS - T0 < MOST )); do
  f=($Q/*.sh(N[1]))
  if [[ -z $f ]]; then
    (( idle++ )); (( idle > 30 )) && break
    sleep 2; continue
  fi
  idle=0
  n=${f:t:r}
  mv $f $D/$n.sh
  echo "start $(date +%T)" > $D/$n.out
  zsh $D/$n.sh >> $D/$n.out 2>&1 < /dev/null
  echo "end $(date +%T)" >> $D/$n.out
done
