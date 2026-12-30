#!/bin/bash -e
#
# Runs certonly-auth.sh and certonly-cleanup.sh in the certbot-dns image against bind (../bind) serving
# a static zone with an _acme-challenge CNAME and the dynamic challenge zone, the way Let's Encrypt sees it.
#
# Usage: test/hooks.sh        KEEP=1 leaves the containers running

SWD=$( cd $(dirname $0); pwd )
PREFIX=dpsrv-certbot-dns-test
BIND=${BIND:-$SWD/../../bind/docker}
WORK=$(mktemp -d /tmp/$PREFIX.XXXXXX)

function log() {
	echo "$(date +%H:%M:%S) $*" >&2
}

function cleanup() {
	if [ "$KEEP" = "1" ]; then
		log "Keeping containers, work dir $WORK"
		return
	fi
	docker rm -f $PREFIX-bind >/dev/null 2>&1 || true
	docker network rm $PREFIX >/dev/null 2>&1 || true
	rm -rf $WORK
}
trap cleanup EXIT

function assert_eq() {
	if [ "$3" != "$2" ]; then
		log "FAIL: $1: expected '$2', got '$3'"
		exit 1
	fi
	log "ok: $1"
}

# hook <script> <domain> <validation>
function hook() {
	docker run --rm --network $PREFIX -v $WORK/bind:/etc/bind:ro \
		-e CERTBOT_DOMAIN=$2 -e CERTBOT_VALIDATION=$3 -e ACME_ZONE=acme.test -e ACME_SERVER=$PREFIX-bind \
		--entrypoint /opt/certbot/$1 $PREFIX
}

# challenge <domain>: follows the CNAME like Let's Encrypt's resolver, bind does not chase it across zones
function challenge() {
	local target=$(docker exec $PREFIX-bind dig +short @127.0.0.1 _acme-challenge.$1 CNAME)
	[ -n "$target" ] || { echo "no CNAME"; return; }
	docker exec $PREFIX-bind dig +short @127.0.0.1 $target TXT | sort | paste -sd" " -
}

log "Building images"
docker build -q -t $PREFIX $SWD/../docker >/dev/null
docker build -q -t $PREFIX-bind $BIND >/dev/null

mkdir -p $WORK/bind/zones
docker run --rm --entrypoint tsig-keygen $PREFIX-bind acme > $WORK/bind/acme.key
cat > $WORK/bind/named.conf <<-EOF
	options { directory "/var/bind"; pid-file "/var/run/named/named.pid"; listen-on { any; }; recursion no; };
	zone "one.test" { type master; file "/etc/bind/zones/one.test"; };
	EOF
cat > $WORK/bind/named.conf.dynamic <<-EOF
	include "/etc/bind/acme.key";
	zone "acme.test" { type master; file "/var/bind/acme.test"; update-policy { grant acme zonesub TXT; }; };
	EOF
printf '$TTL 60\n@ IN SOA ns1.one.test. admin.one.test. ( 1 60 60 60 60 )\n@ NS ns1.one.test.\nns1 A 127.0.0.1\n_acme-challenge.one.test. CNAME one.test.acme.test.\n' > $WORK/bind/zones/one.test
printf '$TTL 60\n@ IN SOA ns1.acme.test. admin.acme.test. ( 1 60 60 60 60 )\n@ NS ns1.acme.test.\nns1 A 127.0.0.1\n' > $WORK/bind/zones/acme.test
chmod -R go+rX $WORK

docker network create $PREFIX >/dev/null
docker run -d --name $PREFIX-bind --network $PREFIX -e NODE_NAME=n1 -e BIND_DYNAMIC_NODE=n1 \
	-v $WORK/bind:/etc/bind:ro $PREFIX-bind >/dev/null
for i in $(seq 20); do
	docker exec $PREFIX-bind dig +short @127.0.0.1 ns1.acme.test A 2>/dev/null | grep -q . && break
	sleep 1
done

# A certificate for one.test and *.one.test validates twice against the same name
hook certonly-auth.sh one.test token-apex
hook certonly-auth.sh '*.one.test' token-wildcard
assert_eq "both challenges served through the CNAME" '"token-apex" "token-wildcard"' "$(challenge one.test)"

hook certonly-cleanup.sh one.test token-apex
assert_eq "cleanup removes only its own value" '"token-wildcard"' "$(challenge one.test)"
hook certonly-cleanup.sh '*.one.test' token-wildcard
assert_eq "cleanup removes the last value" "" "$(challenge one.test)"

docker run --rm --entrypoint tsig-keygen $PREFIX-bind acme > $WORK/wrong.key
assert_eq "auth hook fails with the wrong key" failed "$(docker run --rm --network $PREFIX -v $WORK/wrong.key:/wrong.key:ro \
	-e CERTBOT_DOMAIN=one.test -e CERTBOT_VALIDATION=forged -e ACME_ZONE=acme.test -e ACME_SERVER=$PREFIX-bind -e ACME_KEY=/wrong.key \
	--entrypoint /opt/certbot/certonly-auth.sh $PREFIX >/dev/null 2>&1 && echo succeeded || echo failed)"
assert_eq "nothing published with the wrong key" "" "$(challenge one.test)"

log "PASS"
