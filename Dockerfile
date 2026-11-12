# syntax=docker/dockerfile:1.7
#
# Oracle-capable backend image (node-oracledb Thick mode) built on top of the
# standard published backend image. Replays the `oracle` target of
# backend/Dockerfile.prod for releases where upstream does not publish
# ghcr.io/enterpriseglue/enterpriseglue-the-bridge-oss-backend-oracle.
#
# Build from the repository root, checked out at the same tag as EG_VERSION:
#   docker buildx build --platform linux/amd64,linux/arm64 \
#     --build-arg EG_VERSION=vX.Y.Z -t <registry>/backend-oracle:vX.Y.Z --push .
#
# Runtime (not baked in): mount sqlnet.ora (+ optional tnsnames.ora) read-only and set
#   DATABASE_TYPE=oracle
#   ORACLE_NETWORK_ENCRYPTION=native-aes256-required
#   ORACLE_NET_CONFIG_DIR=/etc/enterpriseglue/oracle
# See docs/reference/oracle-network-security.md.

ARG EG_VERSION=vX.Y.Z
ARG BACKEND_IMAGE=ghcr.io/enterpriseglue/enterpriseglue-the-bridge-oss-backend

# Download Oracle Instant Client Basic, pinned by architecture and SHA256.
FROM node:24-bookworm-slim@sha256:6f7b03f7c2c8e2e784dcf9295400527b9b1270fd37b7e9a7285cf83b6951452d AS oracle-client-download
ARG TARGETARCH
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl unzip \
    && rm -rf /var/lib/apt/lists/*
COPY backend/install-oracle-instant-client.sh /tmp/install-oracle-instant-client.sh
RUN sh /tmp/install-oracle-instant-client.sh "$TARGETARCH"

FROM ${BACKEND_IMAGE}:${EG_VERSION}
USER root
RUN apk add --no-cache libaio
COPY --from=oracle-client-download /opt/oracle /opt/oracle
COPY backend/oracle-runtime-notices.txt /app/ORACLE_RUNTIME_NOTICES
ENV LD_LIBRARY_PATH=/opt/oracle/instantclient_23_26 \
    UV_THREADPOOL_SIZE=32
USER 65532

CMD ["--env-file-if-exists=/conf/enterpriseglue-vars.properties", "dist/backend/src/server.js"]
