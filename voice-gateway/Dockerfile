FROM node:22-alpine
WORKDIR /app
COPY package*.json ./
RUN npm ci --omit=dev
COPY server.js tools.json ./
USER node
CMD ["node", "server.js"]
