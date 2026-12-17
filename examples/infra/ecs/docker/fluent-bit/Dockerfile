# syntax=docker/dockerfile:1.7
# Fluent Bit as the FireLens log router of the ECS task (container log-router).
#
# Built from the v5.2.1 source on Alpine instead of fluent/fluent-bit:5.2.1 (distroless Debian 13):
# that image (2026-12-09, trivy) has libcurl (CVE-2026-12064, CVE-2026-8458) and libsystemd0
# (CVE-2026-16742) with no Debian fix, plus libssl3 and libzstd1 fixes it lacks. Same approach as
# Project Devops/Monitor/image/fluent-bit.dockerfile; here the plugins FireLens needs are kept
# (forward input on the FireLens socket, cloudwatch_logs output, AWS auth from the task role).
# Go back to the upstream image once it scans clean.
ARG ALPINE_VERSION=3.25.0
FROM alpine:${ALPINE_VERSION} AS build
ARG FLUENT_BIT_VERSION=v5.2.1
RUN apk upgrade --no-cache \
 && apk add --no-cache bison=~3 build-base=~0.5 cmake=~4 curl-dev=~8 flex=~2 git=~2 linux-headers=~7 \
      openssl-dev=~3 yaml-dev=~0 zlib-dev=~1
WORKDIR /src
RUN git clone --depth 1 --branch "${FLUENT_BIT_VERSION}" https://github.com/fluent/fluent-bit.git .
WORKDIR /src/build
# CMAKE_POLICY_VERSION_MINIMUM: bundled libraries declare cmake < 3.5, which cmake 4 refuses.
# FLB_AWS (default on) provides cloudwatch_logs; inputs that pull extra libraries are off.
RUN cmake -DCMAKE_POLICY_VERSION_MINIMUM=3.5 \
      -DFLB_SIMD=On -DFLB_RELEASE=On -DFLB_JEMALLOC=On -DFLB_TLS=On -DFLB_SHARED_LIB=Off \
      -DFLB_EXAMPLES=Off -DFLB_HTTP_SERVER=On -DFLB_LOG_NO_CONTROL_CHARS=On -DFLB_AWS=On \
      -DFLB_OUT_CLOUDWATCH_LOGS=On -DFLB_IN_FORWARD=On \
      -DFLB_IN_EXEC=Off -DFLB_IN_SYSTEMD=Off -DFLB_OUT_KAFKA=Off -DFLB_IN_KAFKA=Off -DFLB_OUT_PGSQL=Off \
      .. \
 && make -j "$(getconf _NPROCESSORS_ONLN)" \
 && install -D bin/fluent-bit /out/fluent-bit/bin/fluent-bit

FROM alpine:${ALPINE_VERSION}
# Runtime libraries of the binary (scanelf --needed); apk upgrade picks up later Alpine fixes.
RUN apk upgrade --no-cache \
 && apk add --no-cache ca-certificates=~20 libcurl=~8 libssl3=~3 libcrypto3=~3 yaml=~0 zlib=~1
COPY --from=build /out/fluent-bit/bin/fluent-bit /fluent-bit/bin/fluent-bit
# FireLens bind-mounts its generated config over this path; the default only lets the image start
# on its own (e.g. docker run for a smoke test).
COPY --chmod=0644 fluent-bit.conf /fluent-bit/etc/fluent-bit.conf
# No USER: ECS creates the FireLens socket and config for the image's default user (root). The task
# definition still drops ALL capabilities and mounts the root filesystem read-only.
EXPOSE 2020
ENTRYPOINT ["/fluent-bit/bin/fluent-bit"]
CMD ["-c", "/fluent-bit/etc/fluent-bit.conf"]
