#!/bin/ash -ex

cd $(dirname $0)
WD=$(pwd)
cd -

domains=$($WD/getDomains.sh /etc/bind/zones|tr '\n' ','|sed 's/,$//g')
live=/etc/letsencrypt/live/domain

# The lineage is always "domain", so live/domain/ is the certificate itself and adding or removing zones only
# changes its names. It used to be a symlink to a lineage named after the first domain, which has to go
# before certbot can create the real one.
old=$(readlink $live || true)
[ -z "$old" ] || rm $live

certbot certonly -n --manual --text --agree-tos --preferred-challenges dns \
	--manual-auth-hook $WD/certonly-auth.sh \
	--manual-cleanup-hook $WD/certonly-cleanup.sh \
	--email $LETSENCRYPT_EMAIL \
	--cert-name domain \
	-d "$domains" \
	--expand --keep-until-expiring \
	"$@" || rc=$?

# A failed or --dry-run run does not create it, put the old symlink back
[ -e $live ] || [ -z "$old" ] || ln -s "$old" $live
exit ${rc:-0}
