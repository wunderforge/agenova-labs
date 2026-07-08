FROM python:3.12-slim-bookworm

ENV DEBIAN_FRONTEND=noninteractive \
    PIP_NO_CACHE_DIR=1 \
    PYTHONUNBUFFERED=1

RUN apt-get update && apt-get install -y --no-install-recommends \
      bash git curl ca-certificates gnupg nodejs npm \
    && rm -rf /var/lib/apt/lists/*

# Docker client only. OpenHands uses the host Docker engine through the mounted socket.
RUN install -m 0755 -d /etc/apt/keyrings \
    && curl -fsSL https://download.docker.com/linux/debian/gpg \
       -o /etc/apt/keyrings/docker.asc \
    && echo "deb [signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/debian bookworm stable" \
       > /etc/apt/sources.list.d/docker.list \
    && apt-get update && apt-get install -y --no-install-recommends docker-ce-cli \
    && rm -rf /var/lib/apt/lists/*

COPY --from=ghcr.io/astral-sh/uv:latest /uv /usr/local/bin/uv
RUN uv tool install openhands
ENV PATH="/root/.local/bin:${PATH}"

WORKDIR /lab
COPY gen_chaos_room.py /lab/gen_chaos_room.py
COPY fixtures /lab/fixtures
COPY run_lab.sh /lab/run_lab.sh
COPY scripts /lab/scripts
COPY intercept /lab/intercept
RUN chmod +x /lab/run_lab.sh && mkdir -p /lab/work

ENTRYPOINT ["/lab/run_lab.sh"]
