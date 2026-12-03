# syntax=docker/dockerfile:1
# Unprivileged nginx image: runs as non-root and listens on 8080.
FROM nginxinc/nginx-unprivileged:1.29-alpine
# Pull Alpine security fixes that are newer than the base image
# (Trivy gate failed on a critical CVE in brotli-libs fixed upstream).
USER root
RUN apk upgrade --no-cache
USER 101
COPY nginx.conf /etc/nginx/conf.d/default.conf
COPY public/ /usr/share/nginx/html/
EXPOSE 8080
HEALTHCHECK --interval=10s --timeout=3s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/nginx-health || exit 1
