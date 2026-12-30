#!/bin/ash -e

# Under docker every host runs this and only the dns-main host goes ahead. In k8s it is a single CronJob.
if [ -z "$KUBERNETES_SERVICE_HOST" ]; then
	[ -n $DPSRV_DOMAIN ] || exit 0
	[ -n $DPSRV_REGION ] || exit 0
	[ -n $DPSRV_NODE ] || exit 0
	host dns-main.$DPSRV_DOMAIN | grep -q ${DPSRV_REGION}-${DPSRV_NODE}.$DPSRV_DOMAIN || exit 0
fi

cd $(dirname $0)
WD=$(pwd)
cd -

if [ -n "$*" ]; then
	exec certbot $*
	exit
fi

# Not "certbot renew": certonly requests exactly the zones in named.conf.zones, so added or removed zones
# are picked up, and it does nothing until the certificate is due for renewal.
exec $WD/certonly.sh
