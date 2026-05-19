FROM adguard/adguardhome:latest

USER root
RUN apk add --no-cache gettext python3 py3-bcrypt

COPY docker/common/render-env.sh /docker/common/render-env.sh
COPY docker/adguard/AdGuardHome.yaml.template /docker/adguard/AdGuardHome.yaml.template
COPY docker/adguard/user-rules.custom.txt /docker/adguard/user-rules.custom.txt
COPY docker/adguard/entrypoint.sh /entrypoint.sh

RUN chmod +x /entrypoint.sh /docker/common/render-env.sh

ENTRYPOINT ["/entrypoint.sh"]
