FROM certbot/certbot

RUN apk --update add bind-tools \
	&& rm -rf /var/cache/apk/*

# Paths are recorded in /etc/letsencrypt/renewal/*.conf, keep them
COPY certonly*.sh getDomains.sh docker-entrypoint.sh /opt/certbot/

ENTRYPOINT [ "/opt/certbot/docker-entrypoint.sh" ]
