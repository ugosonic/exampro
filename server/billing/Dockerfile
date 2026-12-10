FROM node:22-alpine
WORKDIR /app
COPY package*.json ./
RUN npm ci --omit=dev
COPY app.js index.js store-verifiers.js ./
USER node
EXPOSE 8001
ENV HOST=0.0.0.0
CMD ["node", "index.js"]
