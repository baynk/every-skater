#!/bin/zsh
# Run build steps and leave a mark when finished: tools/art/run.sh NAME steps...   (log work/art/log/NAME.log, mark work/art/log/NAME.end)
cd "${0:A:h}/../.."
n=$1; shift
rm -f work/art/log/$n.end
tools/art/build.sh "$@" > work/art/log/$n.log 2>&1
echo "exit $?" > work/art/log/$n.end
