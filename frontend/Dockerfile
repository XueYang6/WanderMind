FROM node:24-alpine AS build

RUN corepack enable
WORKDIR /workspace

COPY package.json pnpm-workspace.yaml pnpm-lock.yaml ./
COPY frontend/package.json ./frontend/package.json
RUN pnpm install --frozen-lockfile --filter @wandermind/frontend...

COPY frontend ./frontend
RUN pnpm --filter @wandermind/frontend build

FROM node:24-alpine AS runtime
WORKDIR /app
ENV NODE_ENV=production \
    HOST=0.0.0.0 \
    PORT=3000
COPY --from=build /workspace/frontend/.output ./
EXPOSE 3000
CMD ["node", "server/index.mjs"]
