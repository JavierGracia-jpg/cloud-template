FROM python:3.14-slim

COPY --from=ghcr.io/astral-sh/uv:0.8.13 /uv /usr/local/bin/uv

WORKDIR /app

COPY pyproject.toml uv.lock ./

RUN uv sync --locked --no-dev --no-cache

COPY . .

EXPOSE 8000

CMD ["uv", "run", "--no-sync", "fastapi", "run"]

