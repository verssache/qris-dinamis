# syntax=docker/dockerfile:1.7

# ---------- Build stage ----------
FROM node:22-alpine AS builder

WORKDIR /app

# Install deps using lockfile for reproducible builds
COPY package.json package-lock.json ./
RUN npm ci

# Copy source and build
COPY tsconfig.json tsconfig.node.json vite.config.ts postcss.config.js tailwind.config.ts index.html ./
COPY src ./src
RUN npm run build

# ---------- Runtime stage ----------
FROM nginx:1.27-alpine AS runtime

# Drop the stock default server so our config is the only one loaded
RUN rm -f /etc/nginx/conf.d/default.conf

COPY nginx/nginx.conf /etc/nginx/nginx.conf
COPY nginx/cloudflare.conf /etc/nginx/cloudflare.conf
COPY nginx/conf.d/qris.conf /etc/nginx/conf.d/qris.conf

# Static site
COPY --from=builder /app/dist /usr/share/nginx/html

# Non-privileged runtime: nginx:alpine already runs master as root to bind :80,
# worker processes drop to the nginx user. Nothing extra needed.

EXPOSE 80

# Healthcheck target is /health (localhost-only, bypasses CF allowlist)
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1/health || exit 1

CMD ["nginx", "-g", "daemon off;"]
