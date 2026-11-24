FROM node:24-bookworm-slim AS web
WORKDIR /web
COPY package*.json ./
RUN npm ci --ignore-scripts
COPY index.html vite.config.mts tsconfig.json ./
COPY src ./src
COPY server/src ./server/src
RUN npm run build

FROM node:24-bookworm-slim

RUN apt-get update && apt-get install -y --no-install-recommends openssl && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY server/package*.json ./server/
RUN npm ci --prefix server

COPY server ./server
RUN npm --prefix server run prisma:generate && npm --prefix server run build

COPY --from=web /web/dist ./server/public

ENV NODE_ENV=production
ENV PORT=3000
EXPOSE 3000

WORKDIR /app/server
CMD ["sh", "-c", "npm run prisma:migrate && npm start"]
