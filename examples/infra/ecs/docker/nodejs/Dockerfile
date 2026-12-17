# syntax=docker/dockerfile:1.7
# Node.js application container of the ECS task (listens on 127.0.0.1:3000, behind nginx).
#
# node:24.23.0-alpine (2026-12-09, trivy): Alpine 3.25 packages clean; all HIGH findings (22) are in
# the npm CLI's bundled `tar` (7.5.22, fixed in 8.x), which the app never runs. Dependencies are
# installed in the build stage; the runtime stage removes npm, npx and corepack.
ARG NODE_VERSION=24.23.0
FROM node:${NODE_VERSION}-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci --omit=dev --ignore-scripts && npm cache clean --force && mkdir -p node_modules

FROM node:${NODE_VERSION}-alpine
SHELL ["/bin/ash", "-eo", "pipefail", "-c"]
RUN apk upgrade --no-cache \
 && rm -rf /usr/local/lib/node_modules/npm /usr/local/lib/node_modules/corepack \
      /usr/local/bin/npm /usr/local/bin/npx /usr/local/bin/corepack /opt/yarn-*  \
      /usr/local/bin/yarn /usr/local/bin/yarnpkg
ENV NODE_ENV=production
WORKDIR /app
# Root-owned, read-only for the node user (uid 1000).
COPY --from=build /app/node_modules ./node_modules
COPY package.json ./
COPY src ./src
USER 1000:1000
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD ["node", "-e", "require('http').get('http://127.0.0.1:3000/health', r => process.exit(r.statusCode === 200 ? 0 : 1)).on('error', () => process.exit(1))"]
CMD ["node", "src/server.js"]
