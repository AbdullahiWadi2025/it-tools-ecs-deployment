# ---------- Build Stage ----------
FROM node:lts-alpine AS builder

WORKDIR /app

COPY app/package.json app/pnpm-lock.yaml ./

RUN npm install -g pnpm@9.11.0

RUN pnpm install --frozen-lockfile

COPY app .

RUN pnpm build


# ---------- Runtime Stage ----------
FROM nginx:stable-alpine

COPY --from=builder /app/dist /usr/share/nginx/html

COPY nginx.conf /etc/nginx/nginx.conf

RUN chown -R nginx:nginx /usr/share/nginx/html

USER nginx

EXPOSE 8080

CMD ["nginx", "-g", "daemon off;"]