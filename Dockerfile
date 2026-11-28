# The site, built and served (docs/specs/packaging.md, step 5).
# Build: the Flash client (Haxe 3.2.1, OpenFL), the PixiJS client (Haxe 4.3.7) and the pages, with the tools and
# libraries mise.toml and libs-*.hxml pin. Haxe 3.2.1 and Neko 2.1 exist for x86-64 only: build it for linux/amd64
# (docker build --platform linux/amd64; the CI and the devcontainer do).
# The tools stage is also the devcontainer's image (.devcontainer/devcontainer.json).
FROM ubuntu:24.04 AS tools

# Neko 2.1 links libgc and libpcre; build-flash.sh runs Python; mise and haxelib fetch with curl and git.
RUN apt-get -o Acquire::Retries=5 update \
 && apt-get -o Acquire::Retries=5 install -y --no-install-recommends \
      ca-certificates curl git unzip python3 libgc1 libpcre3 \
 && rm -rf /var/lib/apt/lists/*

ARG MISE_VERSION=v2026.11.3
RUN curl -fsSL "https://github.com/jdx/mise/releases/download/${MISE_VERSION}/mise-${MISE_VERSION}-linux-x64" -o /usr/local/bin/mise \
 && chmod +x /usr/local/bin/mise
ENV MISE_YES=1 \
    PATH="/root/.local/share/mise/shims:${PATH}"

WORKDIR /rockfaller

# Tools, then libraries, each in a layer of its own: they change less often than the game.
COPY mise.toml ./
COPY html5/mise.toml html5/
RUN mise trust mise.toml && mise trust html5/mise.toml && mise install && mise -C html5 install
COPY libs-flash.hxml libs-js.hxml ./
COPY package.json package-lock.json ./
RUN mise run install

FROM tools AS build
COPY . .
RUN mise run web

# Serve: dist/web, by an nginx whose master runs unprivileged too, on port 8080. Caddy, on the VPS, serves the domain.
FROM nginxinc/nginx-unprivileged:1.28-alpine

# The base image often lags behind Alpine's security fixes.
USER root
RUN apk upgrade --no-cache
USER 101

COPY nginx/types.conf /etc/nginx/conf.d/types.conf
COPY --from=build /rockfaller/dist/web /usr/share/nginx/html

EXPOSE 8080

CMD ["nginx", "-g", "daemon off;"]
