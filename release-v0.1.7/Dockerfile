FROM debian:bookworm-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
    bc bison build-essential ca-certificates curl device-tree-compiler flex git libgnutls28-dev \
    libssl-dev python3 python3-dev python3-pyelftools python3-setuptools \
    python3-yaml swig && rm -rf /var/lib/apt/lists/*
