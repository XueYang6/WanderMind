FROM node:24-alpine AS build

RUN corepack enable
WORKDIR /workspace

COPY package.json pnpm-workspace.yaml pnpm-lock.yaml .env.example ./
RUN cp .env.example .env
COPY frontend/package.json ./frontend/package.json
RUN pnpm install --frozen-lockfile --filter @wandermind/frontend... --ignore-scripts

COPY frontend ./frontend
RUN pnpm --filter @wandermind/frontend exec nuxt prepare
RUN pnpm --filter @wandermind/frontend build

FROM node:24-alpine AS runtime
LABEL io.wandermind.project="WanderMind" \
    org.opencontainers.image.title="WanderMind Frontend"

WORKDIR /app
ENV NODE_ENV=production \
    HOST=0.0.0.0 \
    PORT=3000
COPY --from=build --chown=node:node /workspace/frontend/.output ./
USER node
EXPOSE 3000
CMD ["node", "server/index.mjs"]
