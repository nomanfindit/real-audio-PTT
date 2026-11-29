# syntax=docker/dockerfile:1
# SPDX-License-Identifier: Apache-2.0
#
# Local research lab image: floor authority plus the prebuilt Flutter web client.
# Build the web client before building this image:
#   (cd apps/reference_ptt && flutter pub get && flutter build web --no-web-resources-cdn)
#   docker build -t call10-lab .
#
# Development only. The image needs a reachable LiveKit server; see README.md.

FROM --platform=$BUILDPLATFORM node:26-alpine AS build
WORKDIR /lab/services/floor
COPY services/floor/package.json services/floor/package-lock.json ./
RUN npm ci --omit=dev
COPY services/floor/floor.mjs services/floor/server.mjs ./
RUN mkdir .state
COPY apps/reference_ptt/build/web /lab/apps/reference_ptt/build/web
COPY LICENSE NOTICE THIRD_PARTY_NOTICES.md /lab/
COPY third_party /lab/third_party

FROM node:26-alpine
ENV NODE_ENV=production HOST=0.0.0.0 PORT=8080
COPY --from=build --chown=node:node /lab /lab
WORKDIR /lab/services/floor
USER node
EXPOSE 8080
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/api/health >/dev/null || exit 1
CMD ["node", "server.mjs"]
