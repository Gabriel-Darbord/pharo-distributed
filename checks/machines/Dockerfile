# A machine with Pharo and this library. Used by run.sh and wire.sh, which start some of them.
FROM debian:12.8-slim@sha256:d365f4920711a9074c4bcd178e8f457ee59250426441ab2a5f8106ed8fe948eb

ARG PHARO=140

RUN apt-get update \
 && apt-get install --yes --no-install-recommends ca-certificates curl openssl procps python3 tcpdump unzip \
 && rm -rf /var/lib/apt/lists/*

WORKDIR /pharo

RUN set -eu; \
    curl --fail --silent --show-error --location --output vm.zip "https://files.pharo.org/get-files/$PHARO/pharo-vm-Linux-x86_64-stable.zip"; \
    curl --fail --silent --show-error --location --output image.zip "https://files.pharo.org/image/$PHARO/latest-64.zip"; \
    unzip -q vm.zip -d vm; \
    unzip -q image.zip -d image; \
    mv image/*.image image/Pharo.image; \
    mv image/*.changes image/Pharo.changes; \
    rm vm.zip image.zip

COPY src /src
RUN vm/pharo --headless image/Pharo.image eval --save \
    "Metacello new baseline: 'Distributed'; repository: 'tonel:///src'; load: 'all'"
