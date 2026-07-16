# Purpose: Web image — Vite dev server; prod target builds static assets.
# Module: apps.web
# Public: container entry for compose service `web`

FROM node:22-bookworm-slim AS base
WORKDIR /app
RUN corepack enable && corepack prepare pnpm@9.15.0 --activate

FROM base AS deps
COPY package.json pnpm-lock.yaml ./
RUN pnpm install --frozen-lockfile

FROM base AS dev
COPY --from=deps /app/node_modules ./node_modules
COPY package.json pnpm-lock.yaml ./
COPY index.html vite.config.ts tsconfig.json tsconfig.app.json tsconfig.node.json ./
COPY src ./src
EXPOSE ${WEB_PORT:-5173}
# BIND_HOST from env — container listen address for Vite
CMD ["sh", "-c", "pnpm exec vite --host ${BIND_HOST} --port ${WEB_PORT}"]

FROM base AS build
ARG VITE_PUBLIC_API_BASE_URL=/api
ARG VITE_PUBLIC_AGRI_API_BASE_URL=/agri-api
ARG VITE_PUBLIC_PLIB_API_BASE_URL=/plib-api
ARG VITE_PUBLIC_FLOW_API_BASE_URL=/flow-api
ENV VITE_PUBLIC_API_BASE_URL=$VITE_PUBLIC_API_BASE_URL \
    VITE_PUBLIC_AGRI_API_BASE_URL=$VITE_PUBLIC_AGRI_API_BASE_URL \
    VITE_PUBLIC_PLIB_API_BASE_URL=$VITE_PUBLIC_PLIB_API_BASE_URL \
    VITE_PUBLIC_FLOW_API_BASE_URL=$VITE_PUBLIC_FLOW_API_BASE_URL
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN pnpm run build

FROM nginx:1.27-alpine AS prod
COPY --from=build /app/dist /usr/share/nginx/html
COPY nginx.conf /etc/nginx/conf.d/default.conf
EXPOSE 80
CMD ["nginx", "-g", "daemon off;"]
