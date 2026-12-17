#!/bin/sh
# install-local.sh [bindir]
#
# install the current checkout of pasc and pascdb for this machine's user,
# without root: the sources go to ~/lib/pasc, and small launchers to bindir
# (~/bin by default), which must be in the PATH.  Needs python3 3.7 or later.
set -e
src=$(cd "$(dirname "$0")/.." && pwd)
lib="$HOME/lib/pasc"
bindir=${1:-$HOME/bin}
mkdir -p "$lib" "$bindir"
rm -rf "$lib.new"
mkdir "$lib.new"
cp -R "$src/pasc.py" "$src/pascdb.py" "$src/pasclib" "$src/pascdblib" \
	"$src/README.md" "$lib.new/"
find "$lib.new" -name __pycache__ -prune -exec rm -rf {} +
rm -rf "$lib"
mv "$lib.new" "$lib"
for tool in pasc pascdb; do
	cat >"$bindir/$tool" <<END
#!/bin/sh
# $tool: see ~/lib/pasc/README.md
exec python3 "\$HOME/lib/pasc/$tool.py" "\$@"
END
	chmod 755 "$bindir/$tool"
	echo "installed $bindir/$tool"
done
