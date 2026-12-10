FROM ghcr.io/pnpm/pnpm:12-alpine AS base

ARG TARGETARCH
RUN if [ "$TARGETARCH" = "amd64" ]; then apk add --no-cache libatomic; fi

ENV PNPM_HOME=/pnpm

WORKDIR /app
COPY package.json pnpm-lock.yaml pnpm-workspace.yaml ./


FROM base AS prod-deps
RUN --mount=type=cache,id=pnpm,target=/pnpm/store pnpm install --prod --frozen-lockfile


FROM base AS build
RUN --mount=type=cache,id=pnpm,target=/pnpm/store pnpm install --frozen-lockfile
COPY . .
RUN pnpm build


FROM build AS dev
EXPOSE 3000
CMD ["pnpm", "dev"]


FROM alpine:3.25.0 AS runtime

WORKDIR /app

# SQLite defaults to a relative database file under /app; node needs write access.
RUN apk add --no-cache libstdc++ libatomic \
  && addgroup -g 1000 node \
  && adduser -u 1000 -G node -s /bin/sh -D node \
  && chown node:node /app

ENV NODE_ENV=production
ENV PATH="/app/node_modules/.bin:$PATH"

COPY --from=prod-deps /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
COPY templates ./templates

EXPOSE 3000
USER node

CMD ["node", "dist/server.js"]
