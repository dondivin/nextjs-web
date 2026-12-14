# OddsClub — production images (docs/DEPLOYMENT.md). One Dockerfile, two images:
#   docker build --target api -t oddsclub-api .     # Payload, chat, matches, back office /admin, /cms, /docs  (port 3001)
#   docker build --target web -t oddsclub-web .     # the website (no database: reads the API at API_URL)       (port 3000)
# Each runs the normal `next start` server (one long-running process: the live chat keeps its connections in memory).
# The API image keeps the full app so the maintenance commands work inside it:
#   docker exec -it <api container> pnpm seed | pnpm chat:crypto | pnpm data:export
# Configuration comes from environment variables at run time (never baked into the image): see apps/*/.env.example.

FROM node:22.23.5-alpine AS base
RUN apk add --no-cache libc6-compat && corepack enable && corepack prepare pnpm@10.33.0 --activate
WORKDIR /app

# 1. dependencies of the whole workspace (cached while the package files / the lockfile don't change)
FROM base AS deps
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml .npmrc ./
COPY apps/api/package.json apps/api/
COPY apps/web/package.json apps/web/
COPY packages/shared/package.json packages/shared/
RUN pnpm install --frozen-lockfile

# 2. build both apps
FROM base AS build
COPY --from=deps /app ./
COPY . .
ENV NEXT_TELEMETRY_DISABLED=1
# the build only needs placeholders; the real values are given when the containers start
RUN PAYLOAD_SECRET=build-only DATABASE_URL=mongodb://127.0.0.1:27017/build-only OC_AUTO_SEED=false pnpm --filter @oddsclub/api build
RUN pnpm --filter @oddsclub/web build

# 3a. the API
FROM base AS api
ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1 PORT=3001 HOSTNAME=0.0.0.0
COPY --from=build --chown=node:node /app ./
WORKDIR /app/apps/api
USER node
EXPOSE 3001
CMD ["pnpm", "start"]

# 3b. the website
FROM base AS web
ENV NODE_ENV=production NEXT_TELEMETRY_DISABLED=1 PORT=3000 HOSTNAME=0.0.0.0
COPY --from=build --chown=node:node /app ./
WORKDIR /app/apps/web
USER node
EXPOSE 3000
CMD ["pnpm", "start"]
