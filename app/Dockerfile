ARG NGINX_IMAGE=ghcr.io/nginx/nginx-unprivileged:stable-alpine@sha256:4d4a6da0f8f556d28219a23cf9560936a6c340575989adb5446e56847bf74829
FROM ${NGINX_IMAGE}

# Apply available BusyBox security fixes before returning to the runtime user.
USER root
RUN apk upgrade --no-cache busybox busybox-binsh ssl_client

COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY public/index.html public/robots.txt /usr/share/nginx/html/

USER 101:101
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/healthz || exit 1

# Configuration is static; bypass image entrypoint scripts that modify files.
ENTRYPOINT ["nginx"]
CMD ["-g", "daemon off;"]
