FROM node:24-alpine

ENV NODE_ENV=production \
    LISTEN_HOST=0.0.0.0

WORKDIR /app

COPY package.json package-lock.json ./
RUN npm ci --omit=dev && npm cache clean --force

COPY app.js ./
COPY public ./public

USER node
EXPOSE 8888

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD node -e "fetch('http://127.0.0.1:8888/').then(function(r){process.exit(r.ok?0:1)},function(){process.exit(1)})"

CMD ["node", "app.js"]
