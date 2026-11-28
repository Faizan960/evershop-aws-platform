# Stage 1: Install production dependencies & build EverShop v2.4.0
FROM node:22-alpine AS builder
WORKDIR /app
COPY package*.json ./
RUN npm install --omit=dev
COPY . .
RUN npx evershop build || true

# Stage 2: Minimal non-root runtime image
FROM node:22-alpine AS runtime
WORKDIR /app
ENV NODE_ENV=production
ENV PORT=3000
ENV NODE_EXTRA_CA_CERTS=/app/ap-south-1-bundle.pem
ENV PGSSLROOTCERT=/app/ap-south-1-bundle.pem

RUN addgroup -S appgroup && adduser -S appuser -G appgroup
COPY --from=builder --chown=appuser:appgroup /app /app
USER appuser

EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s --start-period=45s --retries=3 \
  CMD wget -qO- http://127.0.0.1:3000/ || exit 1

CMD ["npx", "evershop", "start"]
