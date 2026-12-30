# certbot-dns

One Let's Encrypt certificate for every zone in bind's `named.conf.zones` and its wildcard, validated with DNS-01.

### How challenges are published
Each zone has `_acme-challenge.<zone> CNAME <zone>.acme.dpsrv.me.`, and `acme.dpsrv.me` is a dynamic zone on one
bind node (see `../bind`, "ACME challenge zone"). `certonly-auth.sh` adds the TXT record there with `nsupdate`,
signed with `/etc/bind/acme.key`, and waits until that server answers with it; `certonly-cleanup.sh` removes it.
Nothing goes through git, so a run takes seconds per name.

`ACME_SERVER` (default `cnt-use1-1.dpsrv.me`), `ACME_ZONE` (default `acme.dpsrv.me`) and `ACME_KEY` override the defaults.

### K8s
`k8s/apply.sh` creates a daily CronJob on the `local-registry=true` node, using rc-refresh's checkout there
(`/mnt/data/dpsrv/rc/secrets/{bind,letsencrypt,certbot}`). It always runs `certonly.sh`, which requests exactly the
current zones and does nothing until the certificate is due. The lineage is always `domain`
(`--cert-name domain`), so `live/domain/` is the certificate itself and zone changes never rename it. rc-refresh's
next run commits and pushes the files (its `sync-git.sh` needs `-uall` for the first run, which creates new
directories) and republishes the `letsencrypt-live-domain-*` and istio `domain-credential` secrets.

`docker/build.sh` builds and pushes the image tag in `k8s/01-cronjob.yaml` and drops cached copies from the nodes.
Run once by hand with `kubectl -n dpsrv create job --from=cronjob/certbot-dns certbot-dns-manual`.

### Tests
`test/hooks.sh` runs both hooks in this image against bind (`../bind/docker`) serving a CNAME'd zone and the
dynamic zone, including a forged update with the wrong key.
