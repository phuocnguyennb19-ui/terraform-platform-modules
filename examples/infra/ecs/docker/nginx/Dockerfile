# syntax=docker/dockerfile:1.7
# nginx (ingress container of the ECS task): ALB :8080 -> nodejs on 127.0.0.1:3000.
#
# Built on plain Alpine with Alpine's nginx package instead of nginxinc/nginx-unprivileged:1.30.6-alpine:
# that image (2026-12-09, trivy) ships nginx 1.30.6 with 4 CRITICAL CVEs fixed only in 1.30.7 (no newer
# nginxinc tag yet), plus brotli, libxml2/libxslt, expat, curl, openssl, musl and busybox fixes it lacks.
# Alpine's nginx package carries the fix; libxml2/libxslt (xslt module) and curl are not installed here.
# Go back to the nginxinc image once a tag scans clean.
ARG ALPINE_VERSION=3.25.0
FROM alpine:${ALPINE_VERSION}

SHELL ["/bin/ash", "-eo", "pipefail", "-c"]

# uid/gid 101 match the task definition (values.yml containers.nginx.user) and the nginxinc image;
# creating them first makes the package reuse them. apk upgrade picks up fixes published after the
# base image was built.
RUN apk upgrade --no-cache \
 && addgroup -S -g 101 nginx \
 && adduser -S -D -H -u 101 -G nginx -h /var/lib/nginx -s /sbin/nologin nginx \
 && apk add --no-cache nginx=~1.30 \
 && rm -rf /etc/nginx/http.d /var/lib/nginx/html \
 && ln -sf /dev/stdout /var/log/nginx/access.log \
 && ln -sf /dev/stderr /var/log/nginx/error.log

# Config is baked in and root-owned: the task runs with a read-only root filesystem, nginx writes
# only its pid file and temp dirs under /tmp (an ephemeral task volume).
COPY --chmod=0644 nginx.conf /etc/nginx/nginx.conf
RUN nginx -t -c /etc/nginx/nginx.conf

USER 101:101
EXPOSE 8080
STOPSIGNAL SIGQUIT
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1:8080/nginx-health"]
CMD ["nginx", "-g", "daemon off;"]
