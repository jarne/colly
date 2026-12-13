# syntax=docker/dockerfile:1

# docker container build file
# for: Colly
# created in: 2024 by: @jarne

# Build and dependency install steps, based on Node.js LTS image
FROM node:26-slim AS builder

# Init container work dir and user
WORKDIR /app
RUN chown node:node /app
USER node

# Set CI=true env variable for pnpm, install global npm packages into node user's home
ENV CI=true \
    NPM_CONFIG_PREFIX=/home/node/.npm-global \
    PATH=/home/node/.npm-global/bin:$PATH

# Install pnpm
RUN --mount=type=cache,target=/home/node/.npm,uid=1000,gid=1000 \
    npm install -g pnpm

# Copy back-end dependency manifests into container and set user ownership
COPY --chown=node:node package.json pnpm-lock.yaml pnpm-workspace.yaml ./

# Install back-end dependencies
RUN --mount=type=cache,target=/pnpm/store,uid=1000,gid=1000 \
    pnpm install --frozen-lockfile --store-dir /pnpm/store

# Copy back-end app files into container and set user ownership
COPY --chown=node:node tsconfig.json ./
COPY --chown=node:node src ./src

# Build back-end
RUN pnpm run build

# Copy client dependency manifests into container and set user ownership
COPY --chown=node:node client/package.json client/pnpm-lock.yaml client/pnpm-workspace.yaml ./client/

# Go to static client source folder
WORKDIR /app/client

# Install client dependencies
RUN --mount=type=cache,target=/pnpm/store,uid=1000,gid=1000 \
    pnpm install --frozen-lockfile --store-dir /pnpm/store

# Copy client app files into container and set user ownership
COPY --chown=node:node client ./

# Build client
RUN pnpm run build

# Run-time image, based on Node.js LTS
FROM node:26-slim

# Init container work dir and user
WORKDIR /app
RUN chown node:node /app
USER node

# Install global npm packages into node user's home
ENV NPM_CONFIG_PREFIX=/home/node/.npm-global \
    PATH=/home/node/.npm-global/bin:$PATH

# Install pnpm
RUN --mount=type=cache,target=/home/node/.npm,uid=1000,gid=1000 \
    npm install -g pnpm

# Copy dependencies and build output into container and set user ownership
COPY --chown=node:node package.json docker-cmd.sh userInit.js ./
COPY --from=builder --chown=node:node /app/node_modules ./node_modules
COPY --from=builder --chown=node:node /app/dist ./dist
COPY --from=builder --chown=node:node /app/client/dist ./client/dist

# Run startup commands
CMD ["/bin/sh", "docker-cmd.sh"]

# Open application ports
EXPOSE 3000
