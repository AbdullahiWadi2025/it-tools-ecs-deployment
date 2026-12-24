# ---------- Build Stage ----------
FROM node:22-alpine@sha256:83d923b3c7447fd998cbada9d918d67f64efc7375a104f4ce681f0e8cd496400 AS builder

WORKDIR /app

COPY app/package.json app/pnpm-lock.yaml ./

RUN npm install -g pnpm@9.11.0 && pnpm install --frozen-lockfile

COPY app .

# Exclude demo routes (e.g., /c-lib) in production builds
ENV VITE_VERCEL_ENV=production

RUN pnpm build


# ---------- Runtime Stage ----------
FROM nginx:1.28-alpine@sha256:a8b39bd9cf0f83869a2162827a0caf6137ddf759d50a171451b335cecc87d236 AS runtime

# Static files remain root:root (read-only to the non-root nginx user)
COPY --from=builder /app/dist /usr/share/nginx/html

COPY nginx.conf /etc/nginx/nginx.conf

USER 101:101

EXPOSE 8080

STOPSIGNAL SIGQUIT

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD ["wget", "-q", "-O", "/dev/null", "http://127.0.0.1:8080/health"]

CMD ["nginx", "-g", "daemon off;"]