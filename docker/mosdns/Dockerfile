FROM irinesistiana/mosdns:latest

USER root
RUN apk add --no-cache gettext wget

COPY docker/common/render-env.sh /docker/common/render-env.sh
COPY docker/mosdns/config.yaml.template /docker/mosdns/config.yaml.template
COPY docker/mosdns/entrypoint.sh /entrypoint.sh

RUN chmod +x /entrypoint.sh /docker/common/render-env.sh

ENTRYPOINT ["/entrypoint.sh"]
