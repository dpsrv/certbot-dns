#!/bin/ash -e

domain=${CERTBOT_DOMAIN#\*.}
name=$domain.${ACME_ZONE:-acme.dpsrv.me}.
server=${ACME_SERVER:-cnt-use1-1.dpsrv.me}

echo "$CERTBOT_DOMAIN: removing $CERTBOT_VALIDATION from $name on $server"
nsupdate -k ${ACME_KEY:-/etc/bind/acme.key} <<_EOT_
server $server
update delete $name TXT "$CERTBOT_VALIDATION"
send
_EOT_
