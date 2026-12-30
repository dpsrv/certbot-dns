#!/bin/ash -ex

cd $(dirname $0)
WD=$(pwd)
cd -

domains=$($WD/getDomains.sh /etc/bind/zones|tr '\n' ','|sed 's/,$//g')

# Keep the lineage live/domain points to, so new zones change its names in place. A new lineage would
# land in untracked directories, which rc-refresh (sync-git.sh) does not commit.
current=$(readlink /etc/letsencrypt/live/domain || true)
cert_name=${current##*/}

certbot certonly -n --manual --text --agree-tos --preferred-challenges dns \
	--manual-auth-hook $WD/certonly-auth.sh \
	--manual-cleanup-hook $WD/certonly-cleanup.sh \
	--email $LETSENCRYPT_EMAIL \
	-d "$domains" \
	--expand --keep-until-expiring \
	${cert_name:+--cert-name $cert_name} \
	"$@"

# First run only: point live/domain at the newest lineage
domain=${cert_name:-$(ls -ldtr /etc/letsencrypt/live/*|grep ^d|tail -1|awk '{ print $9 }'|sed 's#^/.*/##g')}

[ ! -L /etc/letsencrypt/live/domain ] || rm  /etc/letsencrypt/live/domain
ln -s /etc/letsencrypt/live/${domain%%,*} /etc/letsencrypt/live/domain
