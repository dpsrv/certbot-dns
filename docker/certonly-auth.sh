#!/bin/ash -e
#
# _acme-challenge.<domain> is a CNAME to <domain>.$ACME_ZONE, a dynamic zone delegated to $ACME_SERVER
# (bind's named.conf.dynamic). Publish the challenge there and wait until that server answers with it.

domain=${CERTBOT_DOMAIN#\*.}
name=$domain.${ACME_ZONE:-acme.dpsrv.me}.
server=${ACME_SERVER:-cnt-use1-1.dpsrv.me}

echo "$CERTBOT_DOMAIN: adding $CERTBOT_VALIDATION to $name on $server"
nsupdate -k ${ACME_KEY:-/etc/bind/acme.key} <<_EOT_
server $server
update add $name 60 TXT "$CERTBOT_VALIDATION"
send
_EOT_

for i in $(seq 30); do
	dig +short @$server $name TXT | grep -q -- "$CERTBOT_VALIDATION" && exit 0
	sleep 2
done
echo "$CERTBOT_DOMAIN: $server does not answer with $CERTBOT_VALIDATION for $name" >&2
exit 1
