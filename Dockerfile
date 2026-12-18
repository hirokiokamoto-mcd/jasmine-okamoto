# syntax=docker/dockerfile:1

#-------------------------------------------------
# uv image

FROM ghcr.io/astral-sh/uv:0.13.10@sha256:a3ea1357342c1a4bf9a0c53a3deb1b55379aefa037338d8113d5771efa01774f AS uv

#-------------------------------------------------
# Base image

FROM python:3.13.18@sha256:80f8a540be36b8fb1251fea043e42ce01539c45232e5d7b032d79f9b0dcb3efc AS base

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

WORKDIR /app

ENV UV_CACHE_DIR=/tmp/.cache/uv \
    UV_COMPILE_BYTECODE=1 \
    UV_LINK_MODE=copy \
    UV_PROJECT_ENVIRONMENT=/app/.venv

RUN --mount=from=uv,source=/uv,target=/bin/uv \
    --mount=type=cache,target=${UV_CACHE_DIR} \
    --mount=type=bind,source=pyproject.toml,target=pyproject.toml \
    --mount=type=bind,source=uv.lock,target=uv.lock \
    uv sync --frozen --no-dev

#-------------------------------------------------
# Production Runner

FROM python:3.13.18-slim@sha256:168d3a5d10f2152f8e8d77b6843ac82c22a846cfefeef7afdf9aa630404e82a7 AS production

WORKDIR /app

ENV PATH="/app/.venv/bin:$PATH" \
    VIRTUAL_ENV="/app/.venv"

RUN <<EOF
  set -eux
  groupadd --gid 10001 appgroup
  useradd --uid 10001 --gid appgroup --home-dir /home/appuser --create-home --shell /usr/sbin/nologin appuser
EOF

COPY --from=base --chown=appuser:appgroup /app/.venv /app/.venv
COPY --chown=appuser:appgroup ./src /app/src

WORKDIR /app/src

# Numeric UID so that runtime non-root checks can resolve it (hadolint DL3066).
# UID only, not UID:GID, so that the supplementary groups of appuser are still resolved.
USER 10001

#-------------------------------------------------
# Development Runner

FROM production AS development

ENV UV_CACHE_DIR=/tmp/.cache/uv \
    UV_PROJECT_ENVIRONMENT=/app/.venv

USER 0

RUN --mount=from=uv,source=/uv,target=/bin/uv \
    --mount=type=cache,target=${UV_CACHE_DIR} \
    --mount=type=bind,source=pyproject.toml,target=pyproject.toml \
    --mount=type=bind,source=uv.lock,target=uv.lock \
    uv sync --frozen

USER 10001

CMD ["sleep", "infinity"]

#-------------------------------------------------
# Streamlit Runner (Sample)

# FROM production AS streamlit
#
# EXPOSE 8501
#
# ENTRYPOINT ["streamlit", "run", "app.py", "--server.address=0.0.0.0", "--browser.gatherUsageStats=false"]
