FROM node:22-alpine

WORKDIR /app

COPY package.json ./
RUN apk add --no-cache git \
  && npm install --omit=dev --no-audit --no-fund \
  && apk del git

COPY index.js ./
COPY src ./src

ENV HOST=0.0.0.0 \
  PORT=7777 \
  DISCOVERY_PORT=0 \
  NODE_ENV=production

EXPOSE 7777

USER node

CMD ["node", "index.js"]
